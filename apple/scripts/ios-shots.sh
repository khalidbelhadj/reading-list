#!/bin/zsh
# Shoots the iPhone screens this polish pass cares about, light and dark.
#   scripts/ios-shots.sh [screen...]   (default: all)  -> build/shots/ios-<screen>-<appearance>.png
cd "${0:A:h}/.."
screens=("$@")
[[ ${#screens} -eq 0 ]] && screens=(panel search:the item capture deck review review:revealed review:drag review:summary review:notes)
for screen in $screens; do
  for appearance in light dark; do
    SHOT_ARGS=-signin-dev SHOT_DELAY=${SHOT_DELAY:-4} scripts/shot.sh ios "$screen" $appearance
  done
done
