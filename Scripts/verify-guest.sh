#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
fixture="$RUNNER_TEMP/rv32.zip"
url="https://raw.githubusercontent.com/cnlohr/mini-rv32ima-images/7da8c6e486b7d510426b5c2283cd338abcf04eb7/images/linux-6.1.14-rv32nommu-cnl-1.zip"
curl --fail --silent --show-error --retry 2 --max-time 60 --max-filesize 2000000 "$url" -o "$fixture"
test "$(git hash-object "$fixture")" = c447c574e48c5345f85a357a360c96ceaf831887
unzip -p "$fixture" Image > "$RUNNER_TEMP/rv32.Image"
xcrun swiftc -D GUEST_BOOT_TEST -swift-version 6 -parse-as-library -O -whole-module-optimization App/Core/Guest/*.swift Scripts/Checks/GuestChecks.swift -o "$RUNNER_TEMP/GuestChecks"
"$RUNNER_TEMP/GuestChecks" "$RUNNER_TEMP/rv32.Image"
