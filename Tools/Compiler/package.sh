#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
FW_DIR="$TOOLCHAIN_WORK/stage/${FRAMEWORK_NAME}.framework"
XC_OUT="$TOOLCHAIN_WORK/stage/${FRAMEWORK_NAME}.xcframework"
rm -rf "$XC_OUT"

# 1. Direct LCToolchain.framework.zip (for in-app download & auto-sign via LCToolchainManager)
ditto -c -k --sequesterRsrc --keepParent "$FW_DIR" "${FRAMEWORK_NAME}-${SWIFT_TAG}.framework.zip"
shasum -a 256 "${FRAMEWORK_NAME}-${SWIFT_TAG}.framework.zip" > "${FRAMEWORK_NAME}-${SWIFT_TAG}.framework.zip.sha256"
cat "${FRAMEWORK_NAME}-${SWIFT_TAG}.framework.zip.sha256"

if [[ "$INCLUDE_XCFRAMEWORK" != true ]]; then exit 0; fi
# 2. LCToolchain.xcframework.zip (for Xcode / SwiftPM / local integration)
xcodebuild -create-xcframework \
  -framework "$FW_DIR" \
  -output "$XC_OUT"
ditto -c -k --sequesterRsrc --keepParent "$XC_OUT" "${FRAMEWORK_NAME}-${SWIFT_TAG}.xcframework.zip"
shasum -a 256 "${FRAMEWORK_NAME}-${SWIFT_TAG}.xcframework.zip" > "${FRAMEWORK_NAME}-${SWIFT_TAG}.xcframework.zip.sha256"
cat "${FRAMEWORK_NAME}-${SWIFT_TAG}.xcframework.zip.sha256"
