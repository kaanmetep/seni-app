#!/bin/bash
# Builds, installs and launches Seni on a connected iPhone (cable or same Wi-Fi after pairing).
#   scripts/run-device.sh            picks the first connected iPhone
#   DEVICE=<udid> scripts/run-device.sh
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/generate.sh
DEVICE="${DEVICE:-$(xcrun devicectl list devices 2>/dev/null | awk '/iPhone/ && /connected|available/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9A-F-]{25,}$/) {print $i; exit}}')}"
[ -n "$DEVICE" ] || { echo "No iPhone found. Plug it in, unlock it, tap 'Trust'."; exit 1; }
# Build for any iOS device; devicectl's CoreDevice id is not an xcodebuild destination id.
xcodebuild -project Seni.xcodeproj -scheme Seni -configuration Debug \
  -destination "generic/platform=iOS" -derivedDataPath build/device -allowProvisioningUpdates -quiet build
APP=build/device/Build/Products/Debug-iphoneos/Seni.app
xcrun devicectl device install app --device "$DEVICE" "$APP"
xcrun devicectl device process launch --device "$DEVICE" app.getseni.ios
