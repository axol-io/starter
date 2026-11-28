#!/bin/sh
# Copy the starter prompt, its checksums and its archive from axol.io, and build
# the site only if the three agree: the archive's SHA-256 must equal the one the
# prompt pins and the one SHA256SUMS lists. Anything else fails, so the last good
# copy stays live.
#
# Usage: sh scripts/sync.sh OUT_DIR
#   SOURCE  where to copy from (default https://axol.io/start); HTTPS only
#   LIVE    the published copy, to skip an unchanged set (default: this
#           repository's Pages address, from GITHUB_REPOSITORY; none locally)
#   FORCE   true to build the site even when the published copy is unchanged
# Writes changed=true|false to $GITHUB_OUTPUT when that is set.
set -eu

source=${SOURCE:-https://axol.io/start}
# GITHUB_REPOSITORY (owner/name) is set in every run, whatever the trigger; the
# schedule event has no repository payload to take the name from.
repository=${GITHUB_REPOSITORY:-}
live=${LIVE:-${repository:+https://${repository%%/*}.github.io/${repository#*/}}}
force=${FORCE:-false}
out=${1:?usage: sh scripts/sync.sh OUT_DIR}
files="agent-setup.txt SHA256SUMS starter.tar.gz"

die() {
  printf 'sync: %s\n' "$1" >&2
  exit 1
}

# HTTPS only, and the source's redirects are not followed: on port 80 a blocking
# ISP answers 200 with its own page, which must never be mistaken for the source.
fetch() {
  curl -fsS --proto =https --proto-redir =https --tlsv1.2 \
    --connect-timeout 10 --max-time 120 --retry 2 -o "$2" "$1"
}

# The published copy, following its redirects (HTTPS only): once the custom
# domain is set, the github.io address answers 301 to it.
fetch_live() {
  curl -fsSL --proto =https --proto-redir =https --tlsv1.2 --max-redirs 3 \
    --connect-timeout 10 --max-time 60 -o "$2" "$1"
}

output() {
  printf 'sync: %s\n' "$2"
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    printf 'changed=%s\n' "$1" >>"$GITHUB_OUTPUT"
  fi
}

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d ' ' -f 1
  else
    shasum -a 256 "$1" | cut -d ' ' -f 1
  fi
}

fetched=$(mktemp -d)
for file in $files; do
  fetch "$source/$file" "$fetched/$file" ||
    die "could not fetch $source/$file; the last good copy stays live"
done

# The one SHA-256 the prompt's download command pins.
pinned=$(grep -oE "printf '%s  starter\.tar\.gz\\\\n' [0-9a-f]{64}" "$fetched/agent-setup.txt" |
  grep -oE '[0-9a-f]{64}$' || true)
[ "$(printf '%s' "$pinned" | grep -c .)" -eq 1 ] ||
  die "the prompt does not pin exactly one starter.tar.gz SHA-256; the last good copy stays live"

listed=$(awk '$2 == "starter.tar.gz" { print $1 }' "$fetched/SHA256SUMS")
[ "$(printf '%s' "$listed" | grep -c .)" -eq 1 ] ||
  die "SHA256SUMS does not list starter.tar.gz exactly once; the last good copy stays live"

actual=$(sha256 "$fetched/starter.tar.gz")
if [ "$actual" != "$pinned" ] || [ "$actual" != "$listed" ]; then
  die "the set disagrees: the prompt pins $pinned, SHA256SUMS lists $listed, the archive is $actual; the last good copy stays live"
fi

# Publish only on change: the published prompt and checksums already match.
if [ "$force" = true ]; then
  printf 'sync: forced; publishing without comparing with the published copy\n'
elif [ -n "$live" ]; then
  printf 'sync: comparing with the published copy at %s\n' "$live"
  published=$(mktemp -d)
  if fetch_live "$live/agent-setup.txt" "$published/agent-setup.txt" 2>/dev/null &&
    fetch_live "$live/SHA256SUMS" "$published/SHA256SUMS" 2>/dev/null &&
    cmp -s "$fetched/agent-setup.txt" "$published/agent-setup.txt" &&
    cmp -s "$fetched/SHA256SUMS" "$published/SHA256SUMS"; then
    output false "unchanged at $actual; nothing to publish"
    exit 0
  fi
fi

mkdir -p "$out"
for file in $files; do
  cp "$fetched/$file" "$out/$file"
done

copied=$(date -u '+%Y-%m-%d %H:%M UTC')
{
  printf '%s\n' '<!doctype html>' '<html lang="en">' '<meta charset="utf-8">' \
    '<meta name="viewport" content="width=device-width, initial-scale=1">' \
    '<title>Axol starter prompt (copy)</title>' \
    '<style>pre { white-space: pre-wrap; }</style>'
  printf '<p>A copy of <a href="https://axol.io/start">https://axol.io/start</a> for networks that cannot reach it, copied %s. Also here: <a href="agent-setup.txt">agent-setup.txt</a>, <a href="starter.tar.gz">starter.tar.gz</a>, <a href="SHA256SUMS">SHA256SUMS</a>.</p>\n' "$copied"
  printf '<pre>'
  sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' "$out/agent-setup.txt"
  printf '</pre>\n'
} >"$out/index.html"

output true "publishing $actual, copied $copied"
