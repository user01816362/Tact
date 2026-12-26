#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
TOOLCHAIN_WORK="$RUNNER_TEMP/lc-toolchain-work"
echo "TOOLCHAIN_WORK=$TOOLCHAIN_WORK" >> "$GITHUB_ENV"
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-path
xcrun --sdk iphoneos --show-sdk-version
brew install cmake ninja || true
cmake --version
ninja --version
mkdir -p "$TOOLCHAIN_WORK/src" "$TOOLCHAIN_WORK/build" "$TOOLCHAIN_WORK/stage"
