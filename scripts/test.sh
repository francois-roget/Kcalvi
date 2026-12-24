#!/bin/sh
# Runs the Domain and Persistence package tests (fast, no simulator) then the app unit tests and
# the UI flows. UI_TESTS=0 skips the UI flows (about 3 minutes).
set -e
cd "$(dirname "$0")/.."
# Simulator to test on; override with SIM_DEVICE="iPhone 17e" ./scripts/test.sh
SIM_DEVICE="${SIM_DEVICE:-iPhone 18 Pro}"
(cd Packages/Domain && swift test)
(cd Packages/Persistence && swift test)
xcodegen generate
if [ "${UI_TESTS:-1}" = "0" ]; then
  ONLY="-only-testing:KcalviTests"
fi
# RESULT_BUNDLE=path/to/Result.xcresult keeps the result bundle (CI uploads it on failure).
# Word splitting of $ONLY and $RESULT_ARGS is intended: both are empty or one option.
RESULT_ARGS=""
if [ -n "${RESULT_BUNDLE:-}" ]; then
  rm -rf "$RESULT_BUNDLE"
  RESULT_ARGS="-resultBundlePath $RESULT_BUNDLE"
fi
# shellcheck disable=SC2086
xcodebuild test -project Kcalvi.xcodeproj -scheme Kcalvi \
  -destination "platform=iOS Simulator,name=$SIM_DEVICE,OS=latest" $ONLY $RESULT_ARGS -quiet
