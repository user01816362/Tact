#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
IOS_SDK_VER="$(xcrun --sdk iphoneos --show-sdk-version)"
FW_DIR="$TOOLCHAIN_WORK/stage/${FRAMEWORK_NAME}.framework"

cat <<EOF > "$FW_DIR/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>${FRAMEWORK_NAME}</string>
  <key>CFBundleIdentifier</key>
  <string>com.livecontainer.studio.toolchain</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${FRAMEWORK_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>FMWK</string>
  <key>CFBundleShortVersionString</key>
  <string>${SWIFT_TAG}</string>
  <key>CFBundleSupportedPlatforms</key>
  <array>
    <string>iPhoneOS</string>
  </array>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>MinimumOSVersion</key>
  <string>${IOS_MIN_VERSION}</string>
  <key>LCSwiftReleaseTag</key>
  <string>${SWIFT_TAG}</string>
  <key>LCBuiltWithSDKVersion</key>
  <string>${IOS_SDK_VER}</string>
</dict>
</plist>
EOF

codesign --force --sign - "$FW_DIR/Plugins"/*.dylib
codesign --force --sign - "$FW_DIR"

echo "=== Verifying exported C symbols ==="
EXPORTS=$(nm -gU "$FW_DIR/${FRAMEWORK_NAME}")
REQUIRED_SYMS=(_otc_frontend _otc_link _otc_link_can_run_again _otc_abi_version)
if [ "$BUILD_MODE" = "from_source" ]; then
  REQUIRED_SYMS+=(_otc_clang)
fi
for sym in "${REQUIRED_SYMS[@]}"; do
  grep -qE " ${sym}$" <<<"$EXPORTS" || { echo "FAIL: missing exported symbol $sym" >&2; exit 1; }
  echo "  OK symbol: $sym"
done

echo "=== Verifying ResourceDir & Plugins ==="
test -f "$FW_DIR/ResourceDir/clang/include/stddef.h"
test -s "$FW_DIR/ResourceDir/libclang_rt.ios.a.lzfse"
test -f "$FW_DIR/Plugins/libMacroOSCompat.dylib"
test -f "$FW_DIR/Plugins/libSwiftInProcPluginServer.dylib"

echo "=== Verifying ZERO raw .a archives & ZERO fat/universal binaries ==="
BAD_ARCHIVES=$(find "$FW_DIR" -type f -name '*.a')
if [ -n "$BAD_ARCHIVES" ]; then
  echo "FAIL: raw .a archives found inside LCToolchain.framework:" >&2
  echo "$BAD_ARCHIVES" >&2
  exit 1
fi

python3 - "$FW_DIR" <<'PY'
import subprocess
import sys
from pathlib import Path

fw_dir = Path(sys.argv[1])
macho_count = 0
for p in sorted(fw_dir.rglob("*")):
    if not p.is_file() or p.is_symlink():
        continue
    with p.open("rb") as f:
        magic = f.read(8)
    if magic.startswith(b"!<arch>\n"):
        raise SystemExit(f"FAIL: raw ar archive magic in {p}")
    desc = subprocess.check_output(["file", "-b", str(p)], text=True).strip()
    if "universal binary" in desc.lower():
        raise SystemExit(f"FAIL: fat/universal binary in {p}: {desc}")
    if "Mach-O" in desc:
        macho_count += 1
        archs = subprocess.check_output(["lipo", "-archs", str(p)], text=True).strip()
        if archs != "arm64":
            raise SystemExit(f"FAIL: {p} has archs={archs!r}, expected 'arm64'")
        build_info = subprocess.check_output(["xcrun", "vtool", "-show-build", str(p)], text=True)
        if "platform IOS" not in build_info and "platform 2" not in build_info:
            raise SystemExit(f"FAIL: {p} is not tagged for iOS:\n{build_info}")
assert macho_count >= 3, f"Expected at least 3 Mach-O binaries in framework, found {macho_count}"
print(f"Signability check PASSED: {macho_count} thin arm64 iOS Mach-O binaries, 0 fat binaries, 0 raw archives")
PY
