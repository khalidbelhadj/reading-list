#!/bin/zsh
# Builds the iPhone app and installs it on a connected iPhone, pointed at
# this Mac's local stack over Wi-Fi (the phone can't reach "localhost").
#   scripts/device.sh            build, install, launch (local stack)
#   scripts/device.sh prod       a Release build against production instead
# A free team's signature lasts 7 days: run it again weekly.
# Needs: an Apple ID in Xcode (Settings > Accounts) for signing, the phone
# unlocked with Developer Mode on, the phone and Mac on the same Wi-Fi, and
# the web server listening on the network:
#   bun run dev --host   (from the repo root, with
#   __VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS=.local)
# TEAM=<team id> picks the signing team; otherwise the first one Xcode knows.
set -uo pipefail
cd "${0:A:h}/.."
mkdir -p build

team=${TEAM:-$(defaults read com.apple.dt.Xcode IDEProvisioningTeamByIdentifier 2>/dev/null \
  | sed -n 's/.*teamID = \([A-Z0-9]*\);.*/\1/p' | head -1)}
[[ -n $team ]] || { print -u2 "device: no signing team. Add your Apple ID in Xcode > Settings > Accounts (or pass TEAM=...)."; exit 1; }

devices=build/devices.json
xcrun devicectl list devices --json-output $devices >/dev/null 2>&1
read -r device udid < <(python3 -I -c '
import json, sys
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    hardware = d["hardwareProperties"]
    if hardware.get("platform") == "iOS" and hardware.get("reality") != "simulated":
        print(d["identifier"], d["hardwareProperties"]["udid"]); break
' $devices)
[[ -n ${device:-} ]] || { print -u2 "device: no iPhone reachable. Unlock it, plug it in or join the Mac's Wi-Fi, and turn on Developer Mode."; exit 1; }

# A free (personal) team can't register the App Group: build without it. The
# app then keeps its database in its own container; widgets show no data.
entitlements=()
defaults read com.apple.dt.Xcode IDEProvisioningTeamByIdentifier 2>/dev/null | grep -q "isFreeProvisioningTeam = 1" \
  && entitlements=(CODE_SIGN_ENTITLEMENTS=)

host="$(scutil --get LocalHostName).local"
configuration=Debug
backend=(RL_SUPABASE_URL="http://$host:54321" RL_API_BASE="http://$host:3000")
if [[ ${1:-} == prod ]]; then
  source scripts/prod-env.sh
  configuration=Release
  backend=("${PROD_SETTINGS[@]}")
  host=production
fi
xcodegen generate --quiet || exit 1
log=build/device-build.log
if ! xcodebuild -project ReadingList.xcodeproj -scheme ReadingListiOS -configuration $configuration \
    -destination "platform=iOS,id=$udid" -derivedDataPath build/DeviceData \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
    -skipPackagePluginValidation -skipMacroValidation \
    CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" DEVELOPMENT_TEAM=$team $entitlements \
    "${backend[@]}" \
    build >"$log" 2>&1; then
  grep -E 'error:|failed with|BUILD FAILED' "$log" | sort -u | head -20 >&2
  print -u2 "device: build FAILED (full log: $log)"
  exit 1
fi
print "device: built against $host"

app="build/DeviceData/Build/Products/$configuration-iphoneos/Reading List.app"
xcrun devicectl device install app --device $device "$app" >/dev/null || exit 1
xcrun devicectl device process launch --device $device com.khalidbelhadj.readinglist.ios >/dev/null || exit 1
print "device: installed and launched"
