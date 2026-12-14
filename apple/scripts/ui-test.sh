#!/bin/zsh
# Runs the iPhone gesture tests with a screen recording.
#   scripts/ui-test.sh   -> build/ui-test/{result.xcresult, review.mov, attachments/}
cd "${0:A:h}/.."
udid=${SIM_UDID:-$(scripts/sim.sh udid)}
out=build/ui-test
rm -rf $out && mkdir -p $out
xcodegen generate --quiet || exit 1
xcodebuild build-for-testing -project ReadingList.xcodeproj -scheme ReadingListiOS -configuration Debug \
  -destination "platform=iOS Simulator,id=$udid" -derivedDataPath build/DerivedData \
  -skipPackagePluginValidation -skipMacroValidation >$out/build.log 2>&1 || { print -u2 "build failed: $out/build.log"; exit 1; }
xcrun simctl io "$udid" recordVideo --codec h264 $out/review.mov 2>$out/record.log &
recorder=$!
xcodebuild test-without-building -project ReadingList.xcodeproj -scheme ReadingListiOS -configuration Debug \
  -destination "platform=iOS Simulator,id=$udid" -derivedDataPath build/DerivedData \
  -resultBundlePath $out/result.xcresult \
  -only-testing:ReadingListiOSUITests >$out/test.log 2>&1
result=$?
kill -INT $recorder 2>/dev/null; wait $recorder 2>/dev/null
xcrun xcresulttool export attachments --path $out/result.xcresult --output-path $out/attachments >/dev/null 2>&1
grep -E "Test Case|error:|TEST (SUCCEEDED|FAILED)" $out/test.log | tail -20
exit $result
