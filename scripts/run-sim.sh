#!/bin/bash
# Builds and launches Seni in the iOS Simulator.
#   scripts/run-sim.sh                 uses "iPhone 17 Pro"
#   SIM="iPhone 17" scripts/run-sim.sh
set -euo pipefail
cd "$(dirname "$0")/.."
SIM="${SIM:-iPhone 17 Pro}"
scripts/generate.sh
xcodebuild -project Seni.xcodeproj -scheme Seni -configuration Debug \
  -destination "platform=iOS Simulator,name=$SIM" -derivedDataPath build/sim -quiet build
APP=build/sim/Build/Products/Debug-iphonesimulator/Seni.app
xcrun simctl boot "$SIM" 2>/dev/null || true
open -a Simulator
xcrun simctl install "$SIM" "$APP"
xcrun simctl launch "$SIM" app.getseni.ios
