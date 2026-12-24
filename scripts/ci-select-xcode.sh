#!/bin/sh
# Selects the newest Xcode installed on the runner and checks it can build the app
# (deployment target iOS 27.0, so Xcode 27 or later).
set -e
newest=$(ls -d /Applications/Xcode_*.app 2>/dev/null | sort -V | tail -1)
if [ -n "$newest" ]; then
  sudo xcode-select -s "$newest/Contents/Developer"
fi
xcodebuild -version
major=$(xcodebuild -version | sed -nE 's/^Xcode ([0-9]+).*/\1/p')
if [ "${major:-0}" -lt 27 ]; then
  echo "::error::Xcode 27 or later is required (iOS 27 deployment target); this runner has Xcode ${major:-unknown}."
  exit 1
fi
