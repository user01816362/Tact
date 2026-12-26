#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
cd "$TOOLCHAIN_WORK/src"
git clone --depth 1 --branch "$SWIFT_TAG" https://github.com/swiftlang/swift.git swift
git clone --depth 1 --branch "$SWIFT_TAG" https://github.com/swiftlang/llvm-project.git llvm-project
git clone --depth 1 --branch "$SWIFT_TAG" https://github.com/swiftlang/swift-cmark.git cmark
git clone --depth 1 --branch "$SWIFT_TAG" https://github.com/swiftlang/swift-syntax.git swift-syntax
git clone --depth 1 --branch "$SWIFT_TAG" https://github.com/swiftlang/swift-corelibs-libdispatch.git swift-corelibs-libdispatch
git clone --depth 1 --branch "$SWIFT_TAG" https://github.com/swiftlang/swift-experimental-string-processing.git swift-experimental-string-processing
