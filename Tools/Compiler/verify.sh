#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
FW_DIR="$TOOLCHAIN_WORK/stage/${FRAMEWORK_NAME}.framework"
if [[ "$REUSE_COMPILER" != true ]]; then
  python3 Tools/Compiler/metadata.py "$FW_DIR" "$(xcrun --sdk iphoneos --show-sdk-version)"
  codesign --force --sign - "$FW_DIR/Plugins"/*.dylib
  codesign --force --sign - "$FW_DIR"
fi
python3 Tools/Compiler/metadata.py "$FW_DIR"
codesign --verify "$FW_DIR"
test -x "$FW_DIR/$FRAMEWORK_NAME"

otool -D "$FW_DIR/$FRAMEWORK_NAME" | grep -Fx "@rpath/$FRAMEWORK_NAME.framework/$FRAMEWORK_NAME"
EXPORTS=$(nm -gU "$FW_DIR/$FRAMEWORK_NAME")
REQUIRED_SYMS=(_otc_frontend _otc_clang _otc_link _otc_link_can_run_again _otc_abi_version)
for sym in "${REQUIRED_SYMS[@]}"; do
  grep -qE " ${sym}$" <<<"$EXPORTS" || { echo "FAIL: missing exported symbol $sym" >&2; exit 1; }
  echo "  OK symbol: $sym"
done

echo "=== Verifying ResourceDir & Plugins ==="
test -f "$FW_DIR/ResourceDir/clang/include/stddef.h"
test -s "$FW_DIR/ResourceDir/libclang_rt.ios.a.lzfse"
test -f "$FW_DIR/Plugins/libMacroOSCompat.dylib"
test -f "$FW_DIR/Plugins/libSwiftInProcPluginServer.dylib"

echo "Checking archives and binary architectures"
BAD_ARCHIVES=$(find "$FW_DIR" -type f -name '*.a')
if [ -n "$BAD_ARCHIVES" ]; then
  echo "FAIL: raw .a archives found inside TCToolchain.framework:" >&2
  echo "$BAD_ARCHIVES" >&2
  exit 1
fi

python3 Tools/Compiler/verify_binaries.py "$FW_DIR"
