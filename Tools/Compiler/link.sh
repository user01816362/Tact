#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
SRC="$TOOLCHAIN_WORK/src"
OUT="$TOOLCHAIN_WORK/build/ios"
PKG_WORK="$TOOLCHAIN_WORK/build/pkg-ios"
FW_DIR="$TOOLCHAIN_WORK/stage/${FRAMEWORK_NAME}.framework"
IOS_SDK_PATH="$(xcrun --show-sdk-path --sdk iphoneos)"
TRIPLE="arm64-apple-ios${IOS_MIN_VERSION}"

rm -rf "$PKG_WORK" "$FW_DIR"
mkdir -p "$PKG_WORK" "$FW_DIR/Plugins" "$FW_DIR/ResourceDir"

xcrun clang++ -c -std=c++17 -O2 -fno-rtti -fno-exceptions -DNDEBUG \
  -DOTC_DEFAULT_TRIPLE="\"${TRIPLE}\"" \
  -target "$TRIPLE" -isysroot "$IOS_SDK_PATH" \
  -I "$SRC/swift/include" -I "$OUT/swift/include" \
  -I "$SRC/llvm-project/llvm/include" -I "$OUT/llvm/include" \
  -I "$SRC/llvm-project/clang/include" -I "$OUT/llvm/tools/clang/include" \
  -I "$SRC/llvm-project/lld/include" \
  "Tools/Compiler/Bridge/Compiler.cpp" -o "$PKG_WORK/otc_shims.o"

# Extract exact static .a/.o inputs and system/Swift link flags from
# swift-frontend and lld ninja link commands (excluding executable main() objects).
python3 Tools/Compiler/link_inputs.py "$OUT/swift" "$OUT/llvm" "$PKG_WORK"

xcrun --sdk iphoneos clang++ -dynamiclib \
  -target "$TRIPLE" -isysroot "$IOS_SDK_PATH" -arch arm64 \
  -install_name "@rpath/${FRAMEWORK_NAME}.framework/${FRAMEWORK_NAME}" \
  -L "$IOS_SDK_PATH/usr/lib/swift" \
  -Wl,-rpath,@loader_path/Plugins \
  -Wl,-rpath,/usr/lib/swift \
  -Wl,-dead_strip \
  -Wl,-exported_symbol,_otc_frontend \
  -Wl,-exported_symbol,_otc_clang \
  -Wl,-exported_symbol,_otc_link \
  -Wl,-exported_symbol,_otc_link_can_run_again \
  -Wl,-exported_symbol,_otc_abi_version \
  "$PKG_WORK/otc_shims.o" \
  @"$PKG_WORK/inputs.rsp" \
  @"$PKG_WORK/sysflags.rsp" \
  -lz -lcompression -lc++ \
  -o "$FW_DIR/${FRAMEWORK_NAME}"

strip -x "$FW_DIR/${FRAMEWORK_NAME}"
ls -lh "$FW_DIR/${FRAMEWORK_NAME}"
