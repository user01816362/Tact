#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
xcrun swiftc -swift-version 6 -parse-as-library \
  App/Core/Compiler/SwiftSource.swift App/Core/Tools/ToolStep.swift \
  App/Core/Conversations/Turn.swift App/Features/Rendering/Reply{Table,Block}.swift \
  Scripts/Checks/TranscriptChecks.swift -o "$RUNNER_TEMP/TranscriptChecks"
"$RUNNER_TEMP/TranscriptChecks"
