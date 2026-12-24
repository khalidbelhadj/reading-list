#!/bin/zsh
# Builds the production Mac app and replaces the copy in /Applications with it.
# The build and signature are checked before the installed app is touched. The
# app is quit normally, never killed, and reopened in the background.
set -euo pipefail
cd "${0:A:h}/.."
installed="/Applications/Reading List.app"
built="build/ReleaseData/Build/Products/Release/Reading List.app"
binary="Contents/MacOS/Reading List"

scripts/release-mac.sh
codesign --verify --deep --strict "$built"

# Copied next to the old app first, so the swap itself is only a rename.
staged="/Applications/.Reading List.installing.app"
trap 'rm -rf "$staged"' EXIT
rm -rf "$staged"
ditto "$built" "$staged"
xattr -dr com.apple.quarantine "$staged" 2>/dev/null || true

# Matched by path: development builds share the name and must keep running.
runningPids() { pgrep -f "^$installed/$binary" || true; }
for pid in $(runningPids); do
  osascript -l JavaScript -e "ObjC.import('AppKit'); $.NSRunningApplication.runningApplicationWithProcessIdentifier($pid).terminate" >/dev/null
done
for attempt in {1..20}; do
  [[ -z $(runningPids) ]] && break
  sleep 0.5
done
[[ -z $(runningPids) ]] || { print -u2 "install: Reading List did not quit, so it was not replaced"; exit 1; }

rm -rf "$installed"
mv "$staged" "$installed"
open -g "$installed"
sleep 5
cmp "$built/$binary" "$installed/$binary"
[[ -n $(runningPids) ]] || { print -u2 "install: replaced, but the app is not running"; exit 1; }
print "install: replaced $installed and reopened it (pid $(runningPids))"
