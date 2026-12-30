#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
FW_DIR="$TOOLCHAIN_WORK/stage/${FRAMEWORK_NAME}.framework"
XC_OUT="$TOOLCHAIN_WORK/stage/${FRAMEWORK_NAME}.xcframework"
rm -rf "$XC_OUT"
# Keep the original bytes and digest when refreshing just the Studio app.
if [[ "$REUSE_COMPILER" == true && ! -f "$TOOLCHAIN_WORK/migrated" ]]; then
  cp "$TOOLCHAIN_WORK/$FRAMEWORK_NAME.framework.zip" "$FRAMEWORK_NAME-$SWIFT_TAG.framework.zip"
else
  ditto -c -k --sequesterRsrc --keepParent "$FW_DIR" "${FRAMEWORK_NAME}-${SWIFT_TAG}.framework.zip"
fi
shasum -a 256 "${FRAMEWORK_NAME}-${SWIFT_TAG}.framework.zip" > "${FRAMEWORK_NAME}-${SWIFT_TAG}.framework.zip.sha256"
cat "${FRAMEWORK_NAME}-${SWIFT_TAG}.framework.zip.sha256"

if [[ "$INCLUDE_XCFRAMEWORK" != true ]]; then exit 0; fi
xcodebuild -create-xcframework \
  -framework "$FW_DIR" \
  -output "$XC_OUT"
ditto -c -k --sequesterRsrc --keepParent "$XC_OUT" "${FRAMEWORK_NAME}-${SWIFT_TAG}.xcframework.zip"
shasum -a 256 "${FRAMEWORK_NAME}-${SWIFT_TAG}.xcframework.zip" > "${FRAMEWORK_NAME}-${SWIFT_TAG}.xcframework.zip.sha256"
cat "${FRAMEWORK_NAME}-${SWIFT_TAG}.xcframework.zip.sha256"
