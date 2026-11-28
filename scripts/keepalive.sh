#!/bin/sh
# GitHub disables a public repository's scheduled workflows after 60 days with
# no repository activity. The sync publishes by Pages deployment, not commits,
# so a quiet starter makes no commits. When the newest commit is 50 days old,
# push one empty commit so the schedule keeps running.
#
# Usage: sh scripts/keepalive.sh   (in a checkout that can push)
set -eu

limit_days=${KEEPALIVE_DAYS:-50}
last=$(git log -1 --format=%ct)
age_days=$(( ($(date +%s) - last) / 86400 ))

if [ "$age_days" -lt "$limit_days" ]; then
  printf 'keepalive: newest commit is %s days old; nothing to do\n' "$age_days"
  exit 0
fi

git -c user.name='github-actions[bot]' \
  -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
  commit --allow-empty --quiet -m "Keep the sync schedule active"
git push --quiet
printf 'keepalive: newest commit was %s days old; pushed an empty commit\n' "$age_days"
