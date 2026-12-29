#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
swiftc -swift-version 6 -parse-as-library \
  App/Core/Providers/TokenUsage.swift App/Core/Plugins/PluginServer.swift \
  App/Core/Identities/Agent.swift App/Core/Bots/ChatBot.swift \
  App/Core/Groups/{BotRoom,GroupDelivery,GroupRecipients,GroupSetup}.swift \
  Scripts/Checks/{GroupChecks,GroupRunner}.swift -o "$RUNNER_TEMP/GroupChecks"
"$RUNNER_TEMP/GroupChecks"
