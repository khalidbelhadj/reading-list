#!/bin/zsh
# Builds both apps (and so the package) into build/DerivedData.
#   scripts/build.sh            both
#   scripts/build.sh mac|ios    one
# The full log of the last build of each app is in build/<app>-build.log.
set -uo pipefail
cd "${0:A:h}/.."
which=${1:-all}
mkdir -p build
xcodegen generate --quiet || exit 1
build() { # label, scheme, destination
  local log=build/$1-build.log
  if xcodebuild -project ReadingList.xcodeproj -scheme "$2" -configuration Debug \
      -destination "$3" -derivedDataPath build/DerivedData \
      -skipPackagePluginValidation -skipMacroValidation build >"$log" 2>&1; then
    print "build: $1 ok"
  else
    grep -E 'error:|warning: .*\.swift|failed with|BUILD FAILED' "$log" | sort -u | head -40 >&2
    print -u2 "build: $1 FAILED (full log: $log)"
    exit 1
  fi
}
[[ $which == all || $which == mac ]] && build mac ReadingListMac 'platform=macOS,arch=arm64'
[[ $which == all || $which == ios ]] && build ios ReadingListiOS "platform=iOS Simulator,id=$(scripts/sim.sh udid)"
exit 0
