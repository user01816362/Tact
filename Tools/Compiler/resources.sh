#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
LLVM_BUILD="$TOOLCHAIN_WORK/build/ios/llvm"
FW_DIR="$TOOLCHAIN_WORK/stage/${FRAMEWORK_NAME}.framework"
RES_DIR="$FW_DIR/ResourceDir"
TC="$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain/usr"

HEADERS=$(ls -d "$LLVM_BUILD"/lib/clang/*/include 2>/dev/null | head -1 || true)
if [ -z "$HEADERS" ]; then
  HEADERS=$(ls -d "$TC"/lib/clang/*/include 2>/dev/null | head -1 || true)
fi
[ -n "$HEADERS" ] || { echo "Missing clang builtin headers in LLVM build or Xcode toolchain" >&2; exit 1; }
MAJOR=$(basename "$(dirname "$HEADERS")")

RT_IOS="$TOOLCHAIN_WORK/prebuilt/libclang_rt.ios.a"
if [ ! -f "$RT_IOS" ]; then
  RT_IOS="$TC/lib/clang/$MAJOR/lib/darwin/libclang_rt.ios.a"
fi
if [ ! -f "$RT_IOS" ]; then
  RT_IOS=$(ls "$TC"/lib/clang/*/lib/darwin/libclang_rt.ios.a 2>/dev/null | head -1 || true)
fi
[ -f "$RT_IOS" ] || { echo "Missing libclang_rt.ios.a in prebuilt archive or $TC/lib/clang/*/lib/darwin" >&2; exit 1; }

rm -rf "$RES_DIR"
mkdir -p "$RES_DIR/clang"
rsync -a "$HEADERS/" "$RES_DIR/clang/include/"

# Thin libclang_rt.ios.a to arm64 outside the framework, then LZFSE-compress
# into ResourceDir so third-party IPA signers never encounter raw `!<arch>` magic.
TMP_RT="$TOOLCHAIN_WORK/stage/libclang_rt.ios.a"
if lipo -info "$RT_IOS" 2>/dev/null | grep -q "Non-fat file"; then
  lipo -archs "$RT_IOS" | tr ' ' '\n' | grep -qx arm64 || { echo "$RT_IOS is not arm64" >&2; exit 1; }
  cp "$RT_IOS" "$TMP_RT"
else
  lipo -archs "$RT_IOS" | tr ' ' '\n' | grep -qx arm64 || { echo "$RT_IOS has no arm64 slice" >&2; exit 1; }
  lipo -thin arm64 "$RT_IOS" -output "$TMP_RT"
fi
/usr/bin/compression_tool -encode -a lzfse \
  -i "$TMP_RT" \
  -o "$RES_DIR/libclang_rt.ios.a.lzfse"
rm -f "$TMP_RT"

echo "ResourceDir: $(ls "$RES_DIR/clang/include" | wc -l | tr -d ' ') headers, clang $MAJOR"
ls -lh "$RES_DIR/libclang_rt.ios.a.lzfse"
