#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
cd "$TOOLCHAIN_WORK/src"

python3 - <<'PY'
from pathlib import Path
import re
import sys

# Patch 1: swift/lib/CompilerSwiftSyntax/CMakeLists.txt
# Add SWIFT_COMPILER_SWIFTSYNTAX_SHARED option and wire BUILD_SHARED_LIBS to it.
swift_syntax_cmake = Path("swift/lib/CompilerSwiftSyntax/CMakeLists.txt")
assert swift_syntax_cmake.is_file(), f"Missing {swift_syntax_cmake}"
text = swift_syntax_cmake.read_text()

anchor = "function(includeSwiftSyntax)\n"
option_line = 'option(SWIFT_COMPILER_SWIFTSYNTAX_SHARED "Build the compiler\'s swift-syntax as shared libraries" ON)\n\n'
assert anchor in text, "Patch 1 failed: could not locate function(includeSwiftSyntax)"
if "SWIFT_COMPILER_SWIFTSYNTAX_SHARED" not in text:
    text = text.replace(anchor, option_line + anchor, 1)

old_shared = "  set(BUILD_SHARED_LIBS ON)\n"
new_shared = "  # ondevice-swift: allow static swift-syntax for an in-process iOS compiler.\n  set(BUILD_SHARED_LIBS ${SWIFT_COMPILER_SWIFTSYNTAX_SHARED})\n"
assert old_shared in text, "Patch 1 failed: could not locate 'set(BUILD_SHARED_LIBS ON)'"
text = text.replace(old_shared, new_shared, 1)
swift_syntax_cmake.write_text(text)

# Verify Patch 1
patched_1 = swift_syntax_cmake.read_text()
assert "option(SWIFT_COMPILER_SWIFTSYNTAX_SHARED" in patched_1
assert "set(BUILD_SHARED_LIBS ${SWIFT_COMPILER_SWIFTSYNTAX_SHARED})" in patched_1
assert "set(BUILD_SHARED_LIBS ON)" not in patched_1
print("Patch 1 verified: swift/lib/CompilerSwiftSyntax/CMakeLists.txt")

# Patch 2: llvm-project/lld/MachO/InputFiles.cpp
# Remove swiftlang's downstream 3-line Mach-O platform killswitch.
lld_input_files = Path("llvm-project/lld/MachO/InputFiles.cpp")
assert lld_input_files.is_file(), f"Missing {lld_input_files}"
lld_text = lld_input_files.read_text()

pattern = re.compile(
    r"[ \t]*// Swift LLVM fork downstream change start\n"
    r'[ \t]*error\("This version of lld does not support linking for platform "[^\n]*\);\n'
    r"[ \t]*return false;\n"
    r"[ \t]*// Swift LLVM fork downstream change end\n"
)
replacement = (
    "  // ondevice-swift: the Swift fork's downstream \"does not support linking for\n"
    "  // platform\" early-return is removed; fall through to upstream's check.\n"
)
lld_patched, count = pattern.subn(replacement, lld_text, count=1)
if count != 1:
    # Fallback: match without comment markers in case tag wording differs slightly
    fallback = re.compile(
        r'[ \t]*error\("This version of lld does not support linking for platform "[^\n]*\);\n'
        r"[ \t]*return false;\n"
    )
    lld_patched, count = fallback.subn(replacement, lld_text, count=1)
assert count == 1, "Patch 2 failed: could not locate swiftlang lld Mach-O platform killswitch"
lld_input_files.write_text(lld_patched)

# Verify Patch 2
final_lld = lld_input_files.read_text()
assert "This version of lld does not support linking for platform" not in final_lld
print("Patch 2 verified: llvm-project/lld/MachO/InputFiles.cpp")
PY

git -C "$TOOLCHAIN_WORK/src/swift" diff -- lib/CompilerSwiftSyntax/CMakeLists.txt
git -C "$TOOLCHAIN_WORK/src/llvm-project" diff -- lld/MachO/InputFiles.cpp
