#!/bin/zsh
# The one simulator the scripts use: an iPhone 17 Pro on iOS 26.
#   scripts/sim.sh name   its name
#   scripts/sim.sh udid   its udid, booting it first
set -euo pipefail
name="iPhone 17 Pro"
case ${1:-udid} in
  name) print "$name" ;;
  udid)
    udid=$(xcrun simctl list devices available -j | /usr/bin/python3 -c "
import json,sys
devices=json.load(sys.stdin)['devices']
for runtime, list in devices.items():
    if 'iOS-26' in runtime:
        for d in list:
            if d['name']=='$name': print(d['udid']); sys.exit()")
    xcrun simctl boot "$udid" 2>/dev/null || true
    xcrun simctl bootstatus "$udid" -b >/dev/null
    print "$udid" ;;
esac
