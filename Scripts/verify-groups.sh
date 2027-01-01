#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
swiftc -swift-version 6 -parse-as-library \
  App/Core/Schedules/ScheduledPrompt.swift App/Core/Conversations/{ActivityRoute,WorkScope}.swift App/Core/SSH/{RemoteShell,DetachedShell,RemoteContainer,ContainerLaunch}.swift App/Core/BrowserStoreID.swift App/Core/Tools/WorkspacePath.swift App/Core/Providers/TokenUsage.swift App/Core/Plugins/PluginServer.swift \
  App/Core/Identities/Agent.swift App/Core/Bots/ChatBot.swift \
  App/Core/Groups/{BotRoom,TeamWorkflow,SharedSpace,GroupDelivery,GroupRecipients,GroupSetup}.swift \
  Scripts/Checks/{GroupChecks,WorkspaceChecks,GroupRunner}.swift -o "$RUNNER_TEMP/GroupChecks"
"$RUNNER_TEMP/GroupChecks"
