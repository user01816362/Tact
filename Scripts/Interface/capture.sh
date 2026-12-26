#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1

# Discover a matching installed phone or tablet without downloading a simulator runtime.
device_id=$(xcrun simctl list devices available -j | python3 -c '
import json, os, sys
devices = json.load(sys.stdin)["devices"]
family = os.environ["DEVICE_FAMILY"]
options = [(tuple(map(int, runtime.split("iOS-")[-1].split("-"))), item["name"], item["udid"])
           for runtime, entries in devices.items() if ".iOS-27-" in runtime
           for item in entries if item["name"].startswith(family)]
if not options:
    sys.exit(f"No {family} simulator installed for iOS 27")
print(max(options)[2])
')
xcrun simctl bootstatus "$device_id" -b
trap 'xcrun simctl shutdown "$device_id"' EXIT

# The runner checkout is disposable. Only the simulator uses this sample data.
cp Scripts/Interface/PreviewApp.swift App/TactApp.swift
sips -z 1024 1024 App/Assets.xcassets/AppIcon.appiconset/Tact.png
xcodegen generate
derived="$RUNNER_TEMP/Preview"
xcodebuild -quiet build -project Tact.xcodeproj -scheme Tact -configuration Debug \
  -destination "platform=iOS Simulator,id=$device_id" -derivedDataPath "$derived"
xcrun simctl install "$device_id" "$derived/Build/Products/Debug-iphonesimulator/Tact.app"

mkdir -p screenshots
for appearance in light dark; do
  xcrun simctl ui "$device_id" appearance "$appearance"
  for screen in new chat agents bots activity library settings; do
    SIMCTL_CHILD_TACT_SCREEN="$screen" xcrun simctl launch --terminate-running-process \
      "$device_id" com.user01816362.Tact
    sleep 3
    name="$screen-$appearance"
    xcrun simctl io "$device_id" screenshot "screenshots/$name.png"
    if [[ "${LOG_PREVIEWS:-false}" == true ]]; then
      # Let reviewers inspect small previews from the log without retrieving the full archive.
      sips -Z 720 -s format jpeg -s formatOptions 78 "screenshots/$name.png" --out "$RUNNER_TEMP/thumb.jpg"
      echo "::group::Preview $name"
      base64 -i "$RUNNER_TEMP/thumb.jpg" -b 256 | sed "s/^/preview-$name /"
      echo "::endgroup::"
    fi
  done
done
