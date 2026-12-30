"""Write metadata on source builds. Reused bundles retain their original SDK and signature."""
import os
from pathlib import Path
import plistlib
import re
import sys

env = os.environ
path = Path(sys.argv[1]) / "Info.plist"
tag = env["SWIFT_TAG"]
name = env["FRAMEWORK_NAME"]
required = {
    "CFBundleExecutable": name,
    "CFBundleName": name,
    "CFBundlePackageType": "FMWK",
    "CFBundleSupportedPlatforms": ["iPhoneOS"],
    "MinimumOSVersion": env["IOS_MIN_VERSION"],
    "TCSwiftReleaseTag": tag,
}
if len(sys.argv) == 3:
    path.write_bytes(plistlib.dumps({
        **required,
        "CFBundleDevelopmentRegion": "en",
        "CFBundleIdentifier": "com.user01816362.Tact.Compiler",
        "CFBundleInfoDictionaryVersion": "6.0",
        "CFBundleShortVersionString": tag.split("-")[1],
        "CFBundleVersion": env["GITHUB_RUN_NUMBER"],
        "TCBuiltWithSDKVersion": sys.argv[2],
        "TactCompilerRevision": env["GITHUB_SHA"],
        "TactCompilerABI": 2,
    }))
else:
    info = plistlib.loads(path.read_bytes())
    for key, value in required.items():
        if info.get(key) != value:
            sys.exit(f"Expected {key} = {value}, got {info.get(key)}. Run a source build.")
    sdk = info.get("TCBuiltWithSDKVersion", "")
    if not re.fullmatch(r"[0-9]+(\.[0-9]+)*", sdk) or int(sdk.split(".")[0]) < 27:
        sys.exit("Missing or incompatible compiler build SDK")
    if info.get("TactCompilerABI", 2) != 2:
        sys.exit("Incompatible compiler ABI")
    print(f"Verified {tag}, iOS SDK {sdk}, minimum iOS {required['MinimumOSVersion']}")
