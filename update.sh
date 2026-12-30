#!/usr/bin/env bash
# Usage: update.sh
# Copies the local branch list, its patches and the saved conflict resolutions it needs, by test-merging what's pushed to the fork.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
sdk=$(cd "$root/../ZHMModSDK" && pwd)
local_list=$root/../ZHMModSDK-Worktrees/combined-branches.txt
export PATCHES_DIR=$root/../ZHMModSDK-Worktrees/combined-patches

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

cp -r "$sdk/.git/rr-cache" "$tmp/all"
find "$tmp/all" -type f -exec touch -d 2000-01-01 {} +

BRANCHES_FILE=$local_list RESOLUTIONS_DIR=$tmp/all SDK_REFERENCE=$sdk "$root/assemble.sh" "$tmp/sdk" "$tmp/notes.md"

# Git touches a postimage when it replays it, so the ones still dated 2000 weren't needed.
mkdir "$tmp/used"
while read -r postimage; do
    entry=$(basename "$(dirname "$postimage")")
    name=$(basename "$postimage")
    mkdir -p "$tmp/used/$entry"
    cp "$postimage" "$(dirname "$postimage")/${name/postimage/preimage}" "$tmp/used/$entry/"
done < <(find "$tmp/sdk/.git/rr-cache" -name 'postimage*' -newermt 2001-01-01)

echo "== Checking the exported resolutions are enough on their own"
BRANCHES_FILE=$local_list RESOLUTIONS_DIR=$tmp/used SDK_REFERENCE=$sdk "$root/assemble.sh" "$tmp/check" "$tmp/notes.md"
if [[ $(git -C "$tmp/sdk" rev-parse 'HEAD^{tree}') != $(git -C "$tmp/check" rev-parse 'HEAD^{tree}') ]]; then
    echo "The exported resolutions give a different result" >&2
    exit 1
fi

cp "$local_list" "$root/branches.txt"
rm -rf "$root/resolutions"
cp -r "$tmp/used" "$root/resolutions"
touch "$root/resolutions/.gitkeep"
rm -rf "$root/patches"
if [[ -d $PATCHES_DIR ]]; then
    cp -r "$PATCHES_DIR" "$root/patches"
fi

git -C "$root" status --short
echo "Review and commit the changes, then push."
