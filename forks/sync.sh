#!/usr/bin/env bash
# Move one fork's `office` branch onto the latest upstream release (docs/forks.md).
#   forks/sync.sh <fork>          try the rebase in a temporary clone, change nothing
#   PUSH=1 forks/sync.sh <fork>   and test it in the fork; if green, move `office` and tag it
set -euo pipefail
name=$1
fork=Wqrld/$name
config=$(jq -e --arg n "$name" '.[$n]' "$(dirname "$0")/forks.json")
upstream=$(jq -r .upstream <<<"$config")
mapfile -t checks < <(jq -r '.checks[]' <<<"$config")
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT

# Issues live here, not in the fork: three of the forks have them disabled.
issues() { GH_TOKEN=${ISSUE_TOKEN:-${GH_TOKEN:-}} gh issue "$@" -R "${GITHUB_REPOSITORY:-Wqrld/office-platform}"; }
fail() {
  echo "::error::$name: $1"
  [[ -z ${PUSH:-} ]] || issues create --title "$title" --body "$1

\`office\` was left at $old. Retried when it or the release changes, or when this is closed.
For a flaky test, re-run the failed job first: an unchanged commit keeps its result.
${RUN_URL:-}"
  exit 1
}

# By version, and only vX.Y.Z: Messages also releases its libraries (jmap-email-0.3.0).
release=$(gh api "repos/$upstream/releases?per_page=100" \
  -q '.[] | select((.draft or .prerelease) | not) | .tag_name' |
  grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1)

git clone -q --filter=blob:none -b office -c credential.helper='!gh auth git-credential' \
  "https://github.com/$fork.git" "$dir"
cd "$dir"
git config user.name "fork-sync"
git config user.email "fork-sync@users.noreply.github.com"
git config commit.gpgsign false
git fetch -q --no-tags "https://github.com/$upstream.git" \
  main:refs/upstream/main "refs/tags/$release:refs/upstream/release"

old=$(git rev-parse HEAD)
base=$(git merge-base HEAD refs/upstream/main)
target=$(git rev-parse "refs/upstream/release^{commit}")
tagged=$(git tag --points-at HEAD --list 'v*-office.*')
title="Fork sync: $name $release"

# Never back to a release older than our base.
if git merge-base --is-ancestor "$target" "$base"; then target=$base; fi
if [[ $target == "$base" && -n $tagged ]]; then
  echo "$name: up to date ($tagged)"
  exit
fi
if [[ -n ${PUSH:-} ]] && issues list --state open --limit 100 --json title,body \
  -q ".[] | select(.title == \"$title\") | .body" | grep -q "$old"; then
  echo "$name: $release already failed for this office branch, see its issue"
  exit
fi

if ! git rebase -q --onto "$target" "$base"; then
  fail "Rebase onto $release stopped at \"$(git log -1 --format=%s REBASE_HEAD)\", in: $(git diff --name-only --diff-filter=U | paste -sd' ')"
fi
new=$(git rev-parse HEAD)
last=$(git tag --list "$release-office.*" | sed 's/.*\.//' | sort -n | tail -1)
tag=$release-office.$((${last:-0} + 1))
echo "$name: $tag, $(git rev-list --count "$target..$new") of $(git rev-list --count "$base..$old") patches"
git log --reverse --format='  %s' "$target..$new"
[[ -n ${PUSH:-} ]] || exit 0

# Against a branch that is exactly the release, the PR shows our patches and nothing else,
# and it runs the project's own CI.
sync=sync-$release
git push -q --force origin "$target:refs/heads/upstream-release" "$new:refs/heads/$sync"
pr=$(gh pr list -R "$fork" --head "$sync" --json url -q '.[0].url // ""')
[[ -n $pr ]] || pr=$(gh pr create -R "$fork" --base upstream-release --head "$sync" \
  --title "$tag" --body "Our patches on $release. Merged by nobody: when green, \`office\` moves here.")
echo "$pr"

# 50 minutes: the App's token lasts an hour.
for ((i = 0; ; i++)); do
  runs=$(gh api --paginate "repos/$fork/commits/$new/check-runs?per_page=100" \
    -q '.check_runs[] | [.name, .status, .conclusion // ""] | @tsv')
  pending=()
  for check in "${checks[@]}"; do
    results=$(awk -F'\t' -v c="$check" '$1 == c {print ($2 == "completed") ? $3 : "pending"}' <<<"$runs")
    if grep -qvE '^(success|pending|)$' <<<"$results"; then fail "$check failed on $pr"; fi
    if [[ -z $results || $results == *pending* ]]; then pending+=("$check"); fi
  done
  ((${#pending[@]})) || break
  ((i < 50)) || fail "No result after 50 minutes for ${pending[*]} on $pr"
  sleep 60
done

refs=("$new:refs/heads/office" "$new:refs/tags/$tag")
[[ -n $tagged || $new == "$old" ]] || refs+=("$old:refs/tags/before-$tag")
git push -q --atomic --force-with-lease="refs/heads/office:$old" origin "${refs[@]}"
gh pr close "$pr" --delete-branch --comment "Green: \`office\` moved, tagged \`$tag\`."
issues list --state open --limit 100 --json number,title \
  -q ".[] | select(.title | startswith(\"Fork sync: $name \")) | .number" |
  while read -r n; do issues close "$n" --comment "Done in $tag."; done
echo "$name: office moved, tagged $tag"
