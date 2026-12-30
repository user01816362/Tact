#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
xcrun swiftc -swift-version 6 -parse-as-library \
  App/Core/Network/*.swift App/Core/Providers/*.swift App/Core/Plugins/{GitHubRepository,GitHubPublishing,WorkflowReport,PluginServer,MCPProtocol,MCPEventReader,PluginDirectory}.swift \
  App/Core/Identities/{Agent,BrowserAccess}.swift App/Core/Bots/{BotInbox,ChatBot}.swift App/Core/Connections/BotRoute.swift \
  App/Core/Groups/{BotRoom,SharedSpace,GroupDelivery,GroupRecipients,GroupSetup}.swift App/Core/Conversations/{Conversation,RunRecovery}.swift \
  App/Core/Connections/{ChannelActions,ChannelRouting,TelegramAPI}.swift App/Core/Compiler/StudioInstallation.swift \
  App/Core/Tools/{ToolOutput,ToolCatalog,ToolPermissions,Delegation}.swift App/Core/Connections/BotDelivery.swift \
  Scripts/Checks/{ProviderChecks,PluginChecks,AgentChecks,BotChecks,GroupChecks,DeliveryChecks,StreamChecks,NetworkChecks}.swift \
  App/Core/Compiler/SwiftSource.swift App/Core/Tools/ToolStep.swift \
  App/Core/Conversations/Turn.swift App/Features/Rendering/Reply{Table,Block,Drawing}.swift \
  Scripts/Checks/TranscriptChecks.swift -o "$RUNNER_TEMP/TranscriptChecks"
"$RUNNER_TEMP/TranscriptChecks"

xcrun swiftc -swift-version 6 -parse-as-library App/Core/Compiler/{SwiftSource,StudioProject}.swift \
  Scripts/Checks/StudioChecks.swift -o "$RUNNER_TEMP/StudioChecks"
"$RUNNER_TEMP/StudioChecks" "$(mktemp -d)" "$(xcrun --sdk iphoneos --show-sdk-path)"
