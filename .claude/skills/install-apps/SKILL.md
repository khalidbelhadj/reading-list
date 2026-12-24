---
name: install-apps
description: Pull main in the main checkout, then build and install the production Reading List apps on this Mac (overwriting /Applications/Reading List.app) and on the iPhone. Use when asked to pull and install, reinstall, update the installed app, or put the latest on the Mac or phone, including as the last step after merging a PR.
---

# Install the apps from main

Pull `main`, install on the Mac, then on the iPhone. Merging is not part of
this: if the user also asked for a merge, finish it first.

Do both devices unless the user named only one. Asking for this is approval to
quit the installed Mac app and overwrite it; don't ask again.

## 1. Check the main checkout

Work in the main checkout, not the worktree you may be in. It is the first
entry of `git worktree list`.

```sh
git fetch origin
git status -sb
git log --oneline HEAD..origin/main
git diff --name-only HEAD...origin/main
```

Uncommitted changes are often another session's work. Never stash, reset,
restore, delete or commit them. Always tell the user which files changed, then:

- **Something under `apple/` or `server/http/openapi.json` changed**
  (untracked files count): stop and ask before pulling or building, because
  the build would include it. Offer to install with those changes, or to build
  a clean `origin/main` from a temporary worktree (the scripts work there).
- **An incoming commit touches a changed file:** the pull will refuse. Stop
  and ask.
- **Anything else:** carry on, and list the files in the final message.

Also stop and ask if the checkout is not on `main` or has unpushed commits.

## 2. Pull

```sh
git pull --ff-only origin main
```

If it fails, report why. Don't force it.

## 3. Install on the Mac

```sh
apple/scripts/install-mac.sh
```

This builds the production release, quits the installed app, overwrites
`/Applications/Reading List.app` and reopens it in the background. It takes a
few minutes, so allow a 10 minute timeout. A failed build leaves the installed
app alone.

Then check that it can open its database (an old bug gave a blank window):

```sh
/usr/bin/log show --last 2m --style compact --predicate 'process == "Reading List"' | grep -i "sqlite error"
```

No output is good.

## 4. Install on the iPhone

The phone is sometimes not available: away, off, or on another network. That
is normal and must not hold up or fail the Mac install. Check first, because
`device.sh` would otherwise build for minutes and then fail:

```sh
xcrun devicectl list devices | grep iPhone | grep -v simulated
```

- **`connected` or `available`:** run `apple/scripts/device.sh prod`, after the
  Mac build has finished (both regenerate the Xcode project). Always pass
  `prod`; without it the app points at the local backend.
- **`unavailable`, or no line:** skip it. Don't wait or poll unless asked. Say
  the phone was skipped, and that once it is unlocked and plugged in or on the
  same Wi-Fi they can ask again or run `apple/scripts/device.sh prod`.

If `device.sh` prints `built against production` and then fails with `Locked`,
the app **is installed**; only the automatic launch failed. Tell the user to
open it themselves. Any other error means it was not installed.

## 5. Report

- The commit now installed, and what the pull brought in.
- Mac and iPhone separately: installed, skipped or failed, and why.
- Uncommitted changes in the main checkout, by file, and whether they are in
  the build.
