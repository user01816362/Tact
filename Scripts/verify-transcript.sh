#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
xcrun swiftc -swift-version 6 -parse-as-library \
  App/Core/Systems/{RegistryHTTP,RegistryPages,RegistryImageSource,OperatingSystemCatalog,RegistryVersion,RegistryVersionCatalog}.swift \
  App/Core/Speech/CTCDecoder.swift App/Core/Schedules/ScheduledPrompt.swift Shared/RunSummary.swift App/Core/Network/*.swift App/Core/Providers/*.swift App/Core/Plugins/{GitHubRepository,GitHubPublishing,RepositoryFiles,GitChangeset,RepositoryChanges,WorkflowReport,PluginServer,MCPProtocol,MCPEventReader,PluginDirectory,PluginAuthorization,PluginLogin,PluginSession}.swift \
  App/Core/Identities/{Agent,BrowserAccess}.swift App/Core/Bots/{BotInbox,ChatBot}.swift App/Core/Connections/BotRoute.swift \
  App/Core/Groups/{BotRoom,SharedSpace,GroupDelivery,GroupRecipients,GroupSetup}.swift App/Core/Conversations/{Conversation,RunRecovery}.swift \
  App/Core/Connections/{ChannelActions,ChannelRouting,TelegramAPI}.swift App/Core/Compiler/{StudioInstallation,StudioRelease}.swift \
  App/Core/Tools/{ToolOutput,ToolCatalog,ToolPermissions,Delegation}.swift App/Core/Connections/BotDelivery.swift \
  Scripts/Checks/{ProviderChecks,PluginChecks,AgentChecks,BotChecks,GroupChecks,DeliveryChecks,StreamChecks,NetworkChecks}.swift \
  App/Core/Compiler/SwiftSource.swift App/Core/Tools/ToolStep.swift \
  App/Core/Conversations/Turn.swift App/Features/Rendering/Reply{Table,Block,Drawing}.swift \
  Scripts/Checks/TranscriptChecks.swift -o "$RUNNER_TEMP/TranscriptChecks"
"$RUNNER_TEMP/TranscriptChecks"

xcrun swiftc -swift-version 6 -parse-as-library App/Core/Identities/{WorkspaceExport,WorkspaceRestore}.swift App/Core/Tools/RunBudget.swift App/Core/Tools/WorkspacePath.swift App/Core/Compiler/{SwiftSource,StudioProject,StudioPackage,StudioArchive}.swift \
  Scripts/Checks/StudioChecks.swift -o "$RUNNER_TEMP/StudioChecks"
studio="$(mktemp -d)"
"$RUNNER_TEMP/StudioChecks" "$studio" "$(xcrun --sdk iphoneos --show-sdk-path)"
unzip -t "$studio/Export.zip"
unzip -q "$studio/Sample.ipa" -d "$studio"
bundle="$studio/Payload/TactProject.app"
test -x "$bundle/TactProject"
test "$(plutil -extract CFBundleIdentifier raw "$bundle/Info.plist")" = org.example.fixture
test "$(xcrun lipo -archs "$bundle/TactProject")" = arm64
