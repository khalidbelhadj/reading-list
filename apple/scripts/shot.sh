#!/bin/zsh
# Launches an app straight onto a screen and saves a screenshot.
#   scripts/shot.sh mac|ios <screen> [light|dark]   -> build/shots/<app>-<screen>-<appearance>.png
# Launches are silent (-muted). SHOT_ARGS adds launch arguments (e.g. SHOT_ARGS=-signin-dev).
# The Mac app stays in the background; ACTIVATE=1 brings it to the front, taking the user's focus.
# KEEP_OPEN=1 leaves the Mac app running.
# Build first (scripts/build.sh). Prints the PNG's path.
set -euo pipefail
cd "${0:A:h}/.."
app=$1; screen=$2; appearance=${3:-light}
mkdir -p build/shots build/tools
out="$PWD/build/shots/$app-${screen//[:\/]/-}-$appearance.png"
products=build/DerivedData/Build/Products
case $app in
  mac)
    [[ -x build/tools/window-id && build/tools/window-id -nt scripts/window-id.swift ]] || swiftc -O scripts/window-id.swift -o build/tools/window-id
    [[ -x build/tools/activate && build/tools/activate -nt scripts/activate.swift ]] || swiftc -O scripts/activate.swift -o build/tools/activate
    # Only copies of this checkout's build, however they were started (by full path or from
    # this folder); other worktrees' copies stay open.
    binary="$PWD/$products/Debug/Reading List.app/Contents/MacOS/Reading List"
    for running in $(pgrep -f "$products/Debug/Reading List.app/Contents/MacOS/Reading List"); do
      [[ $(lsof -a -p $running -d cwd -Fn 2>/dev/null | sed -n 's/^n//p') == $PWD || \
         $(ps -o command= -p $running) == $binary* ]] && kill $running 2>/dev/null
    done
    sleep 0.5
    background=(-background); [[ -n ${ACTIVATE:-} ]] && background=()
    "$binary" -screen "$screen" -appearance "$appearance" $background -muted ${=SHOT_ARGS:-} \
      >build/shots/mac.log 2>&1 &
    pid=$!
    # Settings opens a second window: shoot that one.
    pick=(); [[ $screen == settings* ]] && pick=(smallest)
    sleep ${SHOT_DELAY:-1.5}
    for _ in {1..40}; do window=$(build/tools/window-id $pid $pick 2>/dev/null) && break; sleep 0.25; done
    # In front, the window also shows its active look (coloured traffic lights).
    [[ -n ${ACTIVATE:-} ]] && { build/tools/activate $pid || true; }
    sleep 0.6
    # The window id can go stale as the window settles; look it up again if the capture fails.
    for _ in {1..4}; do
      screencapture -x -o -l "$window" "$out" 2>/dev/null && break
      sleep 0.5; window=$(build/tools/window-id $pid $pick 2>/dev/null) || true
    done
    [[ -n ${KEEP_OPEN:-} ]] || kill $pid 2>/dev/null || true
    ;;
  ios)
    udid=$(scripts/sim.sh udid)
    xcrun simctl ui "$udid" appearance "$appearance"
    xcrun simctl install "$udid" "$products/Debug-iphonesimulator/Reading List.app"
    xcrun simctl terminate "$udid" com.khalidbelhadj.readinglist.ios 2>/dev/null || true
    xcrun simctl launch "$udid" com.khalidbelhadj.readinglist.ios -screen "$screen" -appearance "$appearance" -muted ${=SHOT_ARGS:-} >/dev/null
    sleep ${SHOT_DELAY:-3}
    xcrun simctl io "$udid" screenshot "$out" >/dev/null 2>&1
    ;;
  *) print -u2 "usage: shot.sh mac|ios <screen> [light|dark]"; exit 2 ;;
esac
print "$out"
