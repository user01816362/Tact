#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1

# Discover a matching installed phone or tablet without downloading a simulator runtime.
device_id=$(xcrun simctl list -j | python3 -c '
import json, os, sys
catalog = json.load(sys.stdin)
family = os.environ["DEVICE_FAMILY"]
options = []
for runtime in catalog["runtimes"]:
    if not runtime["identifier"].startswith("com.apple.CoreSimulator.SimRuntime.iOS-27-"):
        continue
    version = tuple(int(part) for part in runtime["version"].split(".") if part.isdigit())
    for item in catalog["devices"].get(runtime["identifier"], []):
        if item.get("isAvailable") and item["name"].startswith(family):
            options.append((version, item["name"], item["udid"]))
if not options:
    sys.exit(f"No {family} simulator installed for iOS 27")
version, name, udid = max(options)
print(f"Using {name} on {version}", file=sys.stderr)
print(udid)
')
# The runner checkout is disposable. Only the simulator uses this sample data.
cp Scripts/Interface/PreviewApp.swift App/TactApp.swift
sips -z 1024 1024 App/Assets.xcassets/AppIcon.appiconset/Tact.png
xcodegen generate
derived="$RUNNER_TEMP/Preview"
xcodebuild -quiet build -project Tact.xcodeproj -scheme Tact -configuration Debug \
  -destination "platform=iOS Simulator,id=$device_id" -derivedDataPath "$derived"
xcrun simctl bootstatus "$device_id" -b
trap 'xcrun simctl shutdown "$device_id"' EXIT

xcrun simctl install "$device_id" "$derived/Build/Products/Debug-iphonesimulator/Tact.app"

container=$(xcrun simctl get_app_container "$device_id" com.user01816362.Tact data)
ready="$container/Documents/.capture-ready"
mkdir -p screenshots
for appearance in light dark; do
  xcrun simctl ui "$device_id" appearance "$appearance"
  for screen in new chat agents bots activity library editor settings; do
    rm -f "$ready"
    SIMCTL_CHILD_TACT_SCREEN="$screen" xcrun simctl launch --terminate-running-process \
      "$device_id" com.user01816362.Tact
    for attempt in {1..60}; do
      if [[ -f "$ready" ]] && [[ "$(cat "$ready")" == "$screen" ]]; then break; fi
      sleep 1
    done
    if [[ ! -f "$ready" || "$(cat "$ready")" != "$screen" ]]; then
      echo "Preview did not present $screen in time" >&2
      exit 1
    fi
    sleep 1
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
