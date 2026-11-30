#!/bin/bash
# Regenerates Seni.xcodeproj from project.yml. Run after adding/removing files.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v xcodegen >/dev/null || { echo "xcodegen missing: brew install xcodegen"; exit 1; }
xcodegen generate --quiet
echo "Seni.xcodeproj ready"
