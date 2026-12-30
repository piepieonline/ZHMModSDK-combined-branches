#!/usr/bin/env bash
# Usage: assemble.sh <target-dir> <notes-file>
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
target=${1:?usage: assemble.sh <target-dir> <notes-file>}
notes=$(realpath -m "${2:?usage: assemble.sh <target-dir> <notes-file>}")
list=${BRANCHES_FILE:-$root/branches.txt}
resolutions=${RESOLUTIONS_DIR:-$root/resolutions}
patches=${PATCHES_DIR:-$root/patches}
upstream_repo=OrfeasZ/ZHMModSDK
fork_repo=piepieonline/ZHMModSDK

export GIT_AUTHOR_NAME=zhm-combined GIT_AUTHOR_EMAIL=zhm-combined@users.noreply.github.com
export GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL

fail() {
    echo "::error::$1"
    if [[ -n ${GITHUB_STEP_SUMMARY:-} ]]; then
        printf '## Assemble failed\n\n%s\n' "$1" >>"$GITHUB_STEP_SUMMARY"
    fi
    exit 1
}

clone_args=(-q --no-checkout -o upstream)
if [[ -n ${SDK_REFERENCE:-} ]]; then
    clone_args+=(--reference "$SDK_REFERENCE")
fi
git clone "${clone_args[@]}" "https://github.com/$upstream_repo.git" "$target"
cd "$target"
git config core.autocrlf false
git config core.longpaths true
git config commit.gpgsign false
git config rerere.enabled true
git config rerere.autoupdate true
mkdir -p .git/rr-cache
cp -a "$resolutions/." .git/rr-cache/
git remote add fork "https://github.com/$fork_repo.git"
git fetch -q fork
git checkout -q -B combined upstream/master

base=$(git rev-parse HEAD)
{
    echo "Unofficial build of [ZHMModSDK](https://github.com/$upstream_repo) with extra branches merged in. Please don't report problems with it upstream."
    echo
    echo "Upstream: [\`${base:0:8}\`](https://github.com/$upstream_repo/commit/$base) $(git log -1 --format=%s)"
    echo
    echo "| Branch | Commit |"
    echo "|---|---|"
} >"$notes"

while read -r -u 3 line || [[ -n $line ]]; do
    branch=$(tr -d '[:space:]' <<<"${line%%#*}")
    [[ -n $branch ]] || continue
    repo=$fork_repo
    name=$branch
    if [[ $branch == *:* ]]; then
        repo=${branch%%:*}/ZHMModSDK
        name=${branch#*:}
        git fetch -q "https://github.com/$repo.git" "+refs/heads/$name:refs/external/$repo/$name" || fail "Couldn't fetch $name from $repo"
        ref=refs/external/$repo/$name
    else
        ref=refs/remotes/fork/$branch
    fi
    tip=$(git rev-parse -q --verify "$ref") || fail "Branch $name doesn't exist on $repo"

    if git merge-base --is-ancestor "$tip" "$base"; then
        echo "::notice::$branch is already in upstream, remove it from branches.txt"
        continue
    fi

    echo "== Merging $branch"
    if ! git merge -q --no-ff -m "Merge branch '$branch' into combined" "$tip"; then
        git rev-parse -q --verify MERGE_HEAD >/dev/null || fail "Couldn't merge $branch"
        unresolved=$(git diff --name-only --diff-filter=U | paste -sd' ')
        [[ -z $unresolved ]] || fail "$branch has conflicts with no saved resolution: $unresolved"
        echo "== Saved resolutions applied for $branch"
        git commit -q --no-edit
    fi

    patch=$patches/${branch//[:\/]/-}.patch
    if [[ -f $patch ]]; then
        git apply --index "$patch" || fail "The patch for $branch doesn't apply"
        git commit -q --amend --no-edit
        echo "== Patched $branch"
    fi
    echo "| [$branch](https://github.com/$repo/tree/$name) | [\`${tip:0:8}\`](https://github.com/$repo/commit/$tip) |" >>"$notes"
done 3<"$list"

# Otherwise crashes in these builds are reported to upstream as if they were official releases.
sentry_source=ZHMModSDK/Src/ModSDK.cpp
sed -i -E 's|"https://[^"]*\.sentry\.io/[0-9]+"|""|' "$sentry_source"
if git diff --quiet -- "$sentry_source" || git grep -qE 'https://[^"]*\.sentry\.io' -- ZHMModSDK Mods; then
    fail "Couldn't remove upstream's crash reporting address"
fi
git commit -q -m "Don't report crashes in unofficial builds to upstream" -- "$sentry_source"

echo "Assembled $(git rev-parse --short HEAD) on upstream $(git rev-parse --short "$base")"
