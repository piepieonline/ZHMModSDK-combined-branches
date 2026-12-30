# ZHMModSDK combined builds

Unofficial builds of [ZHMModSDK](https://github.com/OrfeasZ/ZHMModSDK): the latest upstream `master` plus the branches in [`branches.txt`](branches.txt).

**Please don't report problems with these builds to the ZHMModSDK developers.** Open an issue here instead.

## Installing

Download `ZHMModSDK-Combined-Release.zip` from the latest release and extract it into the game's `Retail` folder, replacing the existing files. To go back, do the same with an [official release](https://github.com/OrfeasZ/ZHMModSDK/releases).

- Crash reporting is turned off in these builds, whatever `crash_reporting` is set to.
- The SDK still tells you about new official versions. Installing one replaces this build.
- The PDB zip is only needed for debugging crashes.
- Each release has its source attached. The branches and commits it was built from are in its notes.

## Making a build

Go to **Actions → Build combined SDK → Run workflow**. It merges the branches from the fork onto upstream's current `master`, builds them and publishes a release. If a branch has a new conflict, it stops before building and names the files.

## Changing branches or fixing a conflict

1. Push the branches to the fork. Only pushed commits are used. Branches in someone else's repo are listed as `owner:branch` and don't need to be on the fork.
2. In `ZHMModSDK-Worktrees`, edit `combined-branches.txt` if needed, run `assemble-combined.sh` and resolve any conflict. A fix needed in a file that doesn't conflict goes in `combined-patches/<branch>.patch`.
3. Run `./update.sh` here. It test-merges the pushed branches and copies the list, the patches and the resolutions they need.
4. Commit and push.
