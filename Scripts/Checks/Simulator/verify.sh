#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1

# Discover a matching installed phone or tablet without downloading a simulator runtime.
device_id=$(xcrun simctl list -j | python3 -c '
import json, os, sys
catalog = json.load(sys.stdin)
family = os.environ.get("DEVICE_FAMILY", "iPhone")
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
cp Scripts/Checks/Simulator/ScenarioApp.swift App/TactApp.swift
cp Scripts/Checks/Simulator/{FixtureTransport,BotScenario,IdentityScenario,ConnectionScenario}.swift App/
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
derived="$RUNNER_TEMP/Scenarios"
xcodebuild -quiet build -project Tact.xcodeproj -scheme Tact -configuration Debug \
  -destination "platform=iOS Simulator,id=$device_id" -derivedDataPath "$derived"
xcrun simctl bootstatus "$device_id" -b
trap 'xcrun simctl shutdown "$device_id"' EXIT

xcrun simctl install "$device_id" "$derived/Build/Products/Debug-iphonesimulator/Tact.app"

container=$(xcrun simctl get_app_container "$device_id" com.user01816362.Tact data)
ready="$container/Documents/.scenarios-passed"
rm -f "$ready"
xcrun simctl launch --terminate-running-process "$device_id" com.user01816362.Tact -AppleLanguages "(ar)" -AppleLocale ar_SA
for attempt in {1..60}; do
  if [[ -f "$ready" ]]; then echo "Offline scenarios passed"; exit 0; fi
  sleep 1
done
echo "Offline scenarios did not complete" >&2
exit 1
