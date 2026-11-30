#!/bin/bash
# Unit tests for SeniCore (pure logic, runs on the Mac).
set -euo pipefail
cd "$(dirname "$0")/../Packages/SeniKit"
swift test --filter SeniCoreTests
