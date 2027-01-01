# Forks

Six apps run from our forks under `github.com/Wqrld`. In each case the fork's git tag (Forms: a `main` commit) pins
both the chart and the images, so going back to upstream means changing a url. The details
are in each app's README, under Pins and Upstream PRs.

| App | Why we fork | Back to upstream when |
|---|---|---|
| Docs | The document title in exports, and a yhub readiness check | Upstream releases both (the title is docs#3163, someone else's PR) |
| Drive | Document thumbnails, rendered by Collabora | Upstream releases the thumbnails feature |
| Calendars | The chart is ours, and upstream's images lack the health endpoints the chart probes, and don't run as non-root | The chart PR lands, in a release with the image fixes |
| Forms | Not a La Suite project: the fork's own chart and images, pinned by `main` commit | Never; it stays the fork |
| Projects | Upstream ships no chart. The image has two fixes: a path check on public files, and a numeric user | The PR lands, and upstream releases both image fixes |
| Messages | Upstream ships no chart, and doesn't publish the spam filter (MPA) image. Plus three MPA and MTA fixes | The PR lands, and upstream publishes the MPA image |

## The `office` branch

Every fork but Forms has one: an upstream release plus our patches, one commit per upstream
PR. A trailer on each commit says where it stands: `Upstream-PR: <url>` (or `none yet`), or
`Fork-only: <reason>`. `git log --format='%s%n  %(trailers)' upstream-release..office` lists them.

- Review changes start in the PR. Cherry-pick them onto `office`, squashed into their commit.
- What a patch needs only to fit a release lives in `office`.
- No CHANGELOG edits on `office`: they conflict on nearly every release.
- Never renumber a migration prod has applied.

## The nightly sync

`.github/workflows/sync-forks.yaml` runs `forks/sync.sh` for each fork in `forks/forks.json`
with `push` on. When upstream has a newer release, or `office` has a commit without a tag, it
rebases `office`, tests it with the fork's own CI (a PR against `upstream-release`, a branch
that is exactly the release), moves `office` and tags `v<release>-office.<n>`. The tag builds
the images, and updatecli proposes the bump here once they exist. **Nothing reaches a cluster
until that bump is merged and released.**

If the rebase conflicts or a check fails, `office` stays where it is and an issue opens here.
Fix `office` by hand. For a flaky test, re-run the failed job in the PR, then close the issue
to retry. `forks/sync.sh <fork>` shows what a sync
would do and changes nothing. To roll back a bump, pin the previous tag; if the new version
migrated the database, that may need a restore too.

It pushes as a GitHub App installed on the five forks (contents, pull requests and workflows:
write; checks: read), from the secrets `FORK_SYNC_CLIENT_ID` and `FORK_SYNC_APP_KEY`.

## Not forks, but pinned to a commit

Two sources are not forks but pin a commit, because upstream has no tag to pin: **Find**
has never cut a release, and **LiveKit**'s chart index stopped updating in mid-2025.
Each app's `source.yaml` explains why.

Check this table on every upstream bump.
