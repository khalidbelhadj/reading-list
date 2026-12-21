#!/bin/zsh
# Renders the app icons from Icon/*.svg into the two asset catalogs.
# Needs librsvg (brew install librsvg). The PNGs are committed, so a build
# never needs this; run it after changing an SVG.
#   Icon/mac.svg  the Mac tile: padded, rounded, with its own shadow
#   Icon/ios.svg  full bleed and opaque: iOS masks and lights it itself
set -euo pipefail
cd "${0:A:h}/.."
command -v rsvg-convert >/dev/null || { print -u2 "icons: needs rsvg-convert (brew install librsvg)"; exit 1; }

mac=Apps/Mac/Assets.xcassets/AppIcon.appiconset
ios=Apps/iOS/Assets.xcassets/AppIcon.appiconset
mkdir -p $mac $ios

for size in 16 32 128 256 512; do
  rsvg-convert -w $size -h $size Icon/mac.svg -o $mac/icon_${size}.png
  rsvg-convert -w $((size * 2)) -h $((size * 2)) Icon/mac.svg -o $mac/icon_${size}@2x.png
done

# The iPhone icon may not carry an alpha channel: round-trip through JPEG.
tmp=$(mktemp -d)
rsvg-convert -w 1024 -h 1024 Icon/ios.svg -o $tmp/icon.png
sips -s format jpeg -s formatOptions 100 $tmp/icon.png --out $tmp/icon.jpg >/dev/null
sips -s format png $tmp/icon.jpg --out $ios/icon_1024.png >/dev/null
rm -rf $tmp
print "icons: wrote $mac and $ios"
