#!/bin/bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
xcrun swiftc -swift-version 6 -parse-as-library \
  App/Core/Performance/PerformanceSample.swift App/Core/Skills/{SkillDocument,SkillStorage,SkillImport}.swift Scripts/Checks/SkillChecks.swift App/Core/Systems/{RegistryHTTP,RegistryPages,RegistryImageSource,OperatingSystemCatalog,RegistryVersion,RegistryVersionCatalog}.swift \
  App/Core/Speech/CTCDecoder.swift App/Core/Schedules/ScheduledPrompt.swift Shared/RunSummary.swift App/Core/Network/*.swift App/Core/Providers/*.swift App/Core/ProviderAuth/{HubLogin,OpenRouterLogin}.swift App/Core/ProviderAuth/Proxy/*.swift App/Core/Plugins/{GitHubRepository,GitHubPublishing,RepositoryFiles,GitChangeset,RepositoryChanges,WorkflowReport,PluginServer,MCPProtocol,MCPEventReader,PluginDirectory,PluginAuthorization,PluginLogin,PluginSession}.swift \
  App/Core/Identities/{Agent,BrowserAccess}.swift App/Core/Bots/{BotInbox,ChatBot}.swift App/Core/Connections/BotRoute.swift \
  App/Core/Groups/{BotRoom,TeamWorkflow,SharedSpace,GroupDelivery,GroupRecipients,GroupSetup}.swift App/Core/Conversations/{Conversation,RunRecovery,ChatOrganization,ParallelCapacity}.swift App/Core/SSH/{WorkerProtocol,HostSnapshot,HostWatch}.swift \
  App/Core/Connections/{ChannelActions,ChannelRouting,TelegramAPI}.swift App/Core/Compiler/{StudioInstallation,StudioRelease}.swift \
  App/Core/Tools/{ToolOutput,ToolCatalog,ToolPermissions,Delegation}.swift App/Core/Connections/BotDelivery.swift \
  Scripts/Checks/{ExecutionChecks,InterfaceChecks,ProviderAuthChecks,ProviderChecks,PluginChecks,AgentChecks,BotChecks,GroupChecks,DeliveryChecks,StreamChecks,NetworkChecks}.swift \
  App/Core/Compiler/SwiftSource.swift App/Core/Tools/ToolStep.swift \
  App/Core/Conversations/Turn.swift App/Features/Rendering/Reply{Table,Block,Drawing}.swift \
  Scripts/Checks/TranscriptChecks.swift -o "$RUNNER_TEMP/TranscriptChecks"
"$RUNNER_TEMP/TranscriptChecks"

xcrun swiftc -swift-version 6 -parse-as-library App/Core/SSH/ScriptRuntime.swift App/Core/Git/{OfflineRepository,GitBranches,GitHistory,GitPack,GitBundle,GitTransfer,GitCheckout}.swift App/Core/Identities/{WorkspaceExport,WorkspaceRestore}.swift App/Core/Tools/RunBudget.swift App/Core/Tools/WorkspacePath.swift App/Core/Compiler/{SwiftSource,StudioProject,StudioPackage,StudioArchive}.swift \
  Scripts/Checks/StudioChecks.swift -o "$RUNNER_TEMP/StudioChecks"
studio="$(mktemp -d)"
fixture="$(mktemp -d)"
git -C "$fixture" init -q -b main
for n in 1 2 3; do
  printf '%04096d\n' "$n" > "$fixture/sample.txt"
  git -C "$fixture" add sample.txt
  git -C "$fixture" -c user.name=Tact -c user.email=test@example.invalid commit -qm "Revision $n"
done
git -C "$fixture" pack-objects --all --stdout > "$studio/fixture.pack"
"$RUNNER_TEMP/StudioChecks" "$studio" "$(xcrun --sdk iphoneos --show-sdk-path)" "$(git -C "$fixture" rev-parse HEAD)"
git clone "$studio/main.bundle" "$studio/checkout"
git -C "$studio/checkout" fsck --strict
test "$(git -C "$studio/checkout" rev-list --count HEAD)" = 2
test "$(cat "$studio/checkout/notes/a.txt")" = second
test "$(git -C "$studio/checkout" show HEAD~1:notes/a.txt)" = first
test "$(wc -c < "$studio/checkout/large.bin")" -eq 65536
git clone "$studio/merged.bundle" "$studio/merged"
git -C "$studio/merged" fsck --strict
test "$(git -C "$studio/merged" rev-parse HEAD^2)" = "$(git -C "$studio/merged" rev-parse origin/feature)"
test "$(cat "$studio/merged/extra.txt")" = feature
test "$(cat "$studio/merged/notes/a.txt")" = third
unzip -t "$studio/Export.zip"
unzip -q "$studio/Sample.ipa" -d "$studio"
bundle="$studio/Payload/TactProject.app"
test -x "$bundle/TactProject"
test "$(plutil -extract CFBundleIdentifier raw "$bundle/Info.plist")" = org.example.fixture
test "$(xcrun lipo -archs "$bundle/TactProject")" = arm64
