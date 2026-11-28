# axol-io/starter

A copy of the Axol contributor-payment starter from [axol.io/start](https://axol.io/start), served at <https://r.axol.io> for networks that cannot reach axol.io.

It serves four things:

- `/starter.tar.gz`: the starter archive;
- `/SHA256SUMS`: its checksums;
- `/agent-setup.txt`: the setup prompt;
- `/`: the prompt as a plain page.

## What to trust

- **The archive copy needs no trust.** The prompt pins the archive's SHA-256, and its download command checks it before unpacking. A wrong or altered archive here is refused, whichever host it came from.
- **The prompt copy is as trustworthy as this repository and axol.io.** It is the prompt that pins that checksum, so whoever can change this repository could change what a copied prompt pins. Copy the prompt from axol.io when you can reach it.

## How it updates

`.github/workflows/sync.yml` runs every 15 minutes and on demand. It needs no secrets.

1. It fetches `agent-setup.txt`, `SHA256SUMS` and `starter.tar.gz` from `https://axol.io/start/`, over HTTPS only.
2. It checks that the three agree: the archive's SHA-256 must equal the one the prompt pins and the one `SHA256SUMS` lists.
3. When they agree and differ from what is published, it deploys all three together, plus the page, to GitHub Pages.
4. If the set disagrees or axol.io cannot be reached, the run fails and the last good copy stays live.

Publishing never makes a commit. GitHub turns off a public repository's schedules after 60 days without "repository activity", and its documentation does not say what counts as activity. So once a week `.github/workflows/keepalive.yml` checks the newest commit.

- When that commit is 50 days old, the workflow adds one empty commit through the Git data API with the workflow's own token.
- GitHub signs a commit made that way, and the branch moves only after GitHub reports the new commit as verified.
- That a commit counts as activity is an assumption, the plainest reading of the word, not something the documentation states.

## Force a sync

```sh
gh workflow run sync.yml --repo axol-io/starter              # publishes only on change
gh workflow run sync.yml --repo axol-io/starter -f force=true # deploys even when unchanged
```

Or use **Actions > Sync from axol.io > Run workflow**, with "force" ticked to deploy even when unchanged. A forced run still checks that the three files agree, and fails without deploying if they do not. If GitHub has turned the schedule off, turn it back on with `gh workflow enable sync.yml --repo axol-io/starter` (and `keepalive.yml`), then run it.

## Local check

```sh
sh scripts/sync.sh /tmp/site   # fetch, verify and build the site into /tmp/site
```
