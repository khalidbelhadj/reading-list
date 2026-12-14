#!/bin/zsh
# Builds the Mac app against production (Release, ad hoc signed) and zips it
# into build/release/. No Apple developer account: on another Mac, unzip,
# move it to Applications, then clear the quarantine flag once:
#   xattr -dr com.apple.quarantine "/Applications/Reading List.app"
set -euo pipefail
cd "${0:A:h}/.."
source scripts/prod-env.sh
mkdir -p build/release
xcodegen generate --quiet
log=build/release-mac.log
xcodebuild -project ReadingList.xcodeproj -scheme ReadingListMac -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build/ReleaseData \
  -skipPackagePluginValidation -skipMacroValidation ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY=- "${PROD_SETTINGS[@]}" build >"$log" 2>&1 \
  || { grep -E 'error:|BUILD FAILED' "$log" | sort -u | head -20 >&2; print -u2 "release: build FAILED ($log)"; exit 1; }
app="build/ReleaseData/Build/Products/Release/Reading List.app"
zip="build/release/Reading-List-mac-$(date +%Y-%m-%d).zip"
rm -f "$zip"
ditto -c -k --keepParent "$app" "$zip"
print "release: $zip ($(du -h "$zip" | cut -f1))"
