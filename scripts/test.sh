#!/bin/sh
# Runs the Domain and Persistence package tests (fast, no simulator) then the app tests.
set -e
cd "$(dirname "$0")/.."
# Simulator to test on; override with SIM_DEVICE="iPhone 17e" ./scripts/test.sh
SIM_DEVICE="${SIM_DEVICE:-iPhone 18 Pro}"
(cd Packages/Domain && swift test)
(cd Packages/Persistence && swift test)
xcodegen generate
xcodebuild test -project Kcalvi.xcodeproj -scheme Kcalvi \
  -destination "platform=iOS Simulator,name=$SIM_DEVICE" -quiet
