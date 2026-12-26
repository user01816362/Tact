# Adapted for Tact from LiveContainer cf50daa (AGPL-3.0).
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
if macho_count < 3:
    raise ValueError(f"Expected at least 3 Mach-O binaries, found {macho_count}")
print(f"Signability check PASSED: {macho_count} thin arm64 iOS Mach-O binaries, 0 fat binaries, 0 raw archives")
