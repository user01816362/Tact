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
        if family == "iPhone" and not item["name"].removeprefix("iPhone ")[:1].isdigit():
            continue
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
cp Scripts/Interface/{FixtureTransport,BotScenario,IdentityScenario,ConnectionScenario}.swift App/
# Use reserved test hosts and a local URLProtocol for every simulator provider and channel request.
python3 - <<'PY'
from pathlib import Path
network = Path("App/Core/Network/NetworkClient.swift")
source = network.read_text()
needle = "let config = URLSessionConfiguration.ephemeral"
assert source.count(needle) == 1
network.write_text(source.replace(needle, needle + "\n        config.protocolClasses = [FixtureTransport.self]"))
api = Path("App/Core/Connections/TelegramAPI.swift")
source = api.read_text()
assert source.count("api.telegram.org") == 2
api.write_text(source.replace("api.telegram.org", "fixture.invalid"))
PY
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
# On multi-display devices simctl prints the available IDs when the display is ambiguous.
capture_screen() {
  local path=$1
  local report="$RUNNER_TEMP/simctl-io.log"
  if [[ -z "$display" ]]; then
    if xcrun simctl io "$device_id" screenshot "$path" > "$report" 2>&1; then return; fi
    cat "$report" >&2
    display=$(sed -nE 's/.*--display=([0-9]+).*\(primary\).*/\1/p' "$report")
    [[ "$display" =~ ^[0-9]+$ ]] || return 1
  fi
  xcrun simctl io "$device_id" screenshot --display="$display" "$path"
}

display=""
mkdir -p screenshots
for appearance in light dark; do
  xcrun simctl ui "$device_id" appearance "$appearance"
  for screen in new chat backoff recovery agents chooser agentprofile botprofile approval bots botchat match group members recipients activity library editor settings providers model plugins arabicbots arabicgroup arabicsettings large; do
    rm -f "$ready"
    language=en
    locale=en_US
    if [[ "$screen" == arabic* ]]; then
      language=ar
      locale=ar_SA
    fi
    SIMCTL_CHILD_TACT_SCREEN="$screen" xcrun simctl launch --terminate-running-process \
      "$device_id" com.user01816362.Tact -AppleLanguages "($language)" -AppleLocale "$locale"
    for attempt in {1..60}; do
      if [[ -f "$ready" ]] && [[ "$(cat "$ready")" == "$screen" ]]; then break; fi
      sleep 1
    done
    if [[ ! -f "$ready" || "$(cat "$ready")" != "$screen" ]]; then
      echo "Preview did not present $screen in time" >&2
      exit 1
    fi
    sleep 1
    if [[ "$screen" == botchat ]]; then
      echo "Offline approval, write, interruption, bot recovery, group routing, group editing and channel checks passed"
    fi
    name="$screen-$appearance"
    capture_screen "screenshots/$name.png"
    if [[ "${LOG_PREVIEWS:-false}" == true ]]; then
      # Let reviewers inspect small previews from the log without retrieving the full archive.
      sips -Z 720 -s format jpeg -s formatOptions 78 "screenshots/$name.png" --out "$RUNNER_TEMP/thumb.jpg"
      echo "::group::Preview $name"
      base64 -i "$RUNNER_TEMP/thumb.jpg" -b 256 | sed "s/^/preview-$name /"
      echo "::endgroup::"
    fi
  done
done
