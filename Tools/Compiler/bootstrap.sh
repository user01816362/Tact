#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
export SWIFT_BUILD_ROOT="$TOOLCHAIN_WORK/build"
export CMAKE_POLICY_VERSION_MINIMUM=3.5

cd "$TOOLCHAIN_WORK/src/swift"
./utils/build-script \
  --release --no-assertions \
  --build-subdir=host \
  --skip-ios --skip-tvos --skip-watchos --skip-xros \
  --skip-build-osx --build-swift-dynamic-stdlib=0 --build-swift-static-stdlib=0 \
  --build-swift-dynamic-sdk-overlay=0 \
  --build-swift-libexec=0 --build-swift-remote-mirror=0 \
  --skip-early-swift-driver --skip-early-swiftsyntax \
  --skip-build-benchmarks --skip-build-compiler-rt \
  --skip-test-swift --no-llvm-include-tests \
  --build-lld \
  --bootstrapping=hosttools \
  --llvm-targets-to-build=AArch64 \
  "--extra-cmake-options=-DSWIFT_BUILD_SWIFT_SYNTAX=ON -DSWIFT_INCLUDE_TESTS=OFF -DSWIFT_INCLUDE_DOCS=OFF -DSWIFT_BUILD_SOURCEKIT=OFF -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_TERMINFO=OFF"

test -x "$TOOLCHAIN_WORK/build/host/llvm-macosx-arm64/bin/llvm-tblgen"
test -x "$TOOLCHAIN_WORK/build/host/llvm-macosx-arm64/bin/clang-tblgen"
test -d "$TOOLCHAIN_WORK/build/host/swift-macosx-arm64/bin"
