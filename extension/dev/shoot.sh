#!/usr/bin/env bash
# DEV ONLY. Screenshots every popup/options state in light and dark into dev/shots/.
# Needs a static server on :8765 serving extension/ (python3 -m http.server 8765).
set -euo pipefail
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
"$dir/make-previews.sh"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
shot() { # name page query width height scheme
  local flags=(--blink-settings=preferredColorScheme=1)
  [ "$6" = dark ] && flags=(--blink-settings=preferredColorScheme=0)
  "$chrome" --headless=new --hide-scrollbars --force-device-scale-factor=2 "${flags[@]}" \
    --virtual-time-budget=2500 --window-size="$4,$5" \
    --screenshot="$dir/shots/$1-$6.png" "http://localhost:8765/dev/$2.html?$3" >/dev/null 2>&1
}
for scheme in light dark; do
  shot popup-unsaved popup "state=unsaved" 360 190 $scheme
  shot popup-just-saved popup "state=unsaved&click=1" 360 190 $scheme
  shot popup-saved popup "state=saved" 360 190 $scheme
  shot popup-long-title popup "state=long" 360 190 $scheme
  shot popup-no-favicon popup "state=nofavicon" 360 190 $scheme
  shot popup-signed-out popup "state=signedout" 360 190 $scheme
  shot popup-error popup "state=error" 360 190 $scheme
  shot popup-unsavable popup "state=unsavable" 360 190 $scheme
  shot options-web options "" 640 420 $scheme
  shot options-mac-dev options "openin=app&dev=1" 640 480 $scheme
done
