#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
export MACOSX_DEPLOYMENT_TARGET=26.0
sources=(App/Core/SSH/WorkerProtocol.swift Tools/Worker/{WorkerStore,WorkerRunner,WorkerPage,WorkerBrowser}.swift)
xcrun swiftc -swift-version 6 -parse-as-library "${sources[@]}" Scripts/Checks/WorkerChecks.swift -o "$RUNNER_TEMP/WorkerChecks"
"$RUNNER_TEMP/WorkerChecks"
xcrun swiftc -swift-version 6 -parse-as-library -O "${sources[@]}" Tools/Worker/WorkerMain.swift -o "$RUNNER_TEMP/tact-worker"
codesign --force --sign - "$RUNNER_TEMP/tact-worker"
cp Tools/Worker/install.sh "$RUNNER_TEMP/install.sh"
tar -czf "$RUNNER_TEMP/tact-worker-macos-$(uname -m).tar.gz" -C "$RUNNER_TEMP" tact-worker install.sh
