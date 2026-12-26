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
test "$(plutil -extract MinimumOSVersion raw Payload/Tact.app/Info.plist)" = 27.0
output=Tact.ipa
if [[ $# == 1 ]]; then
  test -x "$1/LCToolchain"
  mkdir -p Payload/Tact.app/Frameworks
  ditto "$1" Payload/Tact.app/Frameworks/LCToolchain.framework
  output=Tact+Studio.ipa
fi
ditto -c -k --keepParent Payload "$output"
shasum -a 256 "$output" > "$output.sha256"
