#!/bin/sh
# Runs the Domain package tests (fast, no simulator) then the app tests.
set -e
cd "$(dirname "$0")/.."
(cd Packages/Domain && swift test)
xcodegen generate
xcodebuild test -project Kcalvi.xcodeproj -scheme Kcalvi \
  -destination 'platform=iOS Simulator,name=iPhone 17' -quiet
