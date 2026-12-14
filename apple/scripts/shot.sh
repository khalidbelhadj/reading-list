#!/bin/zsh
# Launches an app straight onto a screen and saves a screenshot.
#   scripts/shot.sh mac|ios <screen> [light|dark]   -> build/shots/<app>-<screen>-<appearance>.png
# SHOT_ARGS adds launch arguments (e.g. SHOT_ARGS=-signin-dev).
# Build first (scripts/build.sh). Prints the PNG's path.
set -euo pipefail
cd "${0:A:h}/.."
app=$1; screen=$2; appearance=${3:-light}
mkdir -p build/shots build/tools
out="$PWD/build/shots/$app-${screen//[:\/]/-}-$appearance.png"
products=build/DerivedData/Build/Products
case $app in
  mac)
    [[ -x build/tools/window-id ]] || swiftc -O scripts/window-id.swift -o build/tools/window-id
    pkill -f 'Reading List.app/Contents/MacOS' 2>/dev/null || true
    sleep 0.5
    "$products/Debug/Reading List.app/Contents/MacOS/Reading List" -screen "$screen" -appearance "$appearance" ${=SHOT_ARGS:-} \
      >build/shots/mac.log 2>&1 &
    pid=$!
    for _ in {1..40}; do window=$(build/tools/window-id $pid 2>/dev/null) && break; sleep 0.25; done
    sleep ${SHOT_DELAY:-1.5}
    screencapture -x -o -l "$window" "$out"
    [[ -n ${KEEP_OPEN:-} ]] || kill $pid 2>/dev/null || true
    ;;
  ios)
    udid=$(scripts/sim.sh udid)
    xcrun simctl ui "$udid" appearance "$appearance"
    xcrun simctl install "$udid" "$products/Debug-iphonesimulator/Reading List.app"
    xcrun simctl terminate "$udid" com.khalidbelhadj.readinglist.ios 2>/dev/null || true
    xcrun simctl launch "$udid" com.khalidbelhadj.readinglist.ios -screen "$screen" -appearance "$appearance" ${=SHOT_ARGS:-} >/dev/null
    sleep ${SHOT_DELAY:-3}
    xcrun simctl io "$udid" screenshot "$out" >/dev/null 2>&1
    ;;
  *) print -u2 "usage: shot.sh mac|ios <screen> [light|dark]"; exit 2 ;;
esac
print "$out"
