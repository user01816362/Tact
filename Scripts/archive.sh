#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
sips -z 1024 1024 App/Assets.xcassets/AppIcon.appiconset/Tact.png
xcodegen generate
xcodebuild -version
xcodebuild archive -project Tact.xcodeproj -scheme Tact -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$RUNNER_TEMP/Tact.xcarchive" \
  CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER" CODE_SIGNING_ALLOWED=NO
mkdir Payload
ditto "$RUNNER_TEMP/Tact.xcarchive/Products/Applications/Tact.app" Payload/Tact.app
test -x Payload/Tact.app/Tact
test -x Payload/Tact.app/PlugIns/TactWidget.appex/TactWidget
for bundle in Payload/Tact.app Payload/Tact.app/PlugIns/TactWidget.appex; do
  test "$(plutil -extract MinimumOSVersion raw "$bundle/Info.plist")" = 27.0
done
python3 - <<'PY'
import plistlib
from pathlib import Path

app = plistlib.loads(Path("Payload/Tact.app/Info.plist").read_bytes())
if "fetch" not in app.get("UIBackgroundModes", []) or "com.user01816362.Tact.prompts" not in app.get("BGTaskSchedulerPermittedIdentifiers", []):
    raise SystemExit("Missing scheduled message background registration")
orientations = app.get("UISupportedInterfaceOrientations~ipad", app.get("UISupportedInterfaceOrientations", []))
for suffix in ("Portrait", "PortraitUpsideDown", "LandscapeLeft", "LandscapeRight"):
    if "UIInterfaceOrientation" + suffix not in orientations:
        raise SystemExit(f"Missing iPad orientation {suffix}")
print("Verified all four iPad orientations in the archive")
root = Path("Payload/Tact.app")
for bundle, key, info_key in [
    (root, "Bots", "NSLocalNetworkUsageDescription"),
    (root / "PlugIns/TactWidget.appex", "Activity", "CFBundleDisplayName"),
]:
    arabic = bundle / "ar.lproj"
    for table, required in [("Localizable", key), ("InfoPlist", info_key)]:
        strings = plistlib.loads((arabic / (table + ".strings")).read_bytes())
        if not any("\u0600" <= c <= "\u06ff" for c in strings.get(required, "")):
            raise SystemExit(f"Missing Arabic {required} in {bundle.name}")
    print(f"Verified Arabic interface and property list in {bundle.name}")
PY
output=Tact.ipa
if [[ $# == 1 ]]; then
  test -x "$1/TCToolchain"
  mkdir -p Payload/Tact.app/Frameworks
  ditto "$1" Payload/Tact.app/Frameworks/TCToolchain.framework
  output=Tact+Studio.ipa
fi
ditto -c -k --keepParent Payload "$output"
shasum -a 256 "$output" > "$output.sha256"
