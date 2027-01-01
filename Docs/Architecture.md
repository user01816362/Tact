---
title: "Tact architecture"
date: 2026-12-26
last_updated: 2026-12-31
version: 1.0.0
status: development
audience: [engineering]
---

# Tact architecture

> **BLUF:** The selected profile supplies the workspace for five tabs. Each workspace owns its archive, draft, active task and pending approval. A profile switch replaces the visible view hierarchy and keeps the previous workspace alive.

**Contents**

- [Follow a request](#follow-a-request)
- [Trace a group reply](#trace-a-group-reply)
- [Keep credentials and data separate](#keep-credentials-and-data-separate)
- [Prepare Linux images](#prepare-linux-images)

## Follow a request

[ChatSelection](../App/Core/Conversations/ChatSelection.swift) keeps drafts in memory by thread, new agent or room. [ChatRun](../App/Core/Conversations/ChatRun.swift) starts direct and connector requests without borrowing a different conversation’s draft. [ActivityFeed](../App/Core/Conversations/ActivityFeed.swift) projects the archive into direct turns and group tasks. Each new branch marks copied context so the feed can omit it.

Figure 1 shows which path can invoke a tool.

```mermaid
flowchart TD
    accTitle: Request paths by conversation type
    accDescr: Groups can use scoped shared reads. Direct requests can call tools when the saved policy permits it.
    A[Workspace] --> B{Conversation}
    B -->|Group| C[Select branch and speaker]
    C --> D[Stream reply]
    B -->|Direct| E{Tool policy}
    E -->|Chat only| D
    E -->|Ask| F{Approval}
    F -->|Denied| G[Return denial]
    F -->|Granted| H[Run tool]
    E -->|Automatic| H
    H --> I[Return result to model]
    G --> I
    I --> J[Record outcome]
    D --> J
```

*Figure 1. Each profile runs one parent task at a time. Delegated requests are children of that task.*

Direct tasks accept up to eight tool calls per model response and ten rounds. A cancellation prevents subsequent work. Completed writes remain in place. See [AgentRun.swift](../App/Core/Tools/AgentRun.swift) and [Delegation.swift](../App/Core/Tools/Delegation.swift).

## Trace a group reply

[Team review](../App/Core/Groups/TeamWorkflow.swift) pairs a writer with another bot and records each stage on its message. The [shared tool loop](../App/Core/Groups/GroupTools.swift) handles only discussion search and shared notes. It cannot dispatch private tools. See [skills and team tasks](SkillsAndTeams.md).

**Table 1. Local group record identifiers in [BotRoom.swift](../App/Core/Groups/BotRoom.swift).**

| Field | Meaning |
| --- | --- |
| Room ID | Stable conversation identity within the profile |
| Task ID | One submitted request or regeneration, shared by its replies |
| Message ID | One stored entry, including stopped and failed replies |
| Author ID | Agent profile that generated the message, absent for the user |
| Parent ID | Previous entry on this branch |
| Retry ID | Original answer when regenerating |

[GroupRecipients](../App/Core/Groups/GroupRecipients.swift) resolves mentions against the complete roster before checking paused identities. Both the composer and the runner use this resolver. An explicit selection defines reply order and must agree with any mentions. The archive records recipient IDs and display names at send time. [Group editing](../App/Core/Groups/GroupEditing.swift) preserves the room ID and history across membership edits.

[GroupRun](../App/Core/Groups/GroupRun.swift) walks at most 24 completed ancestors and takes up to 8,000 characters per entry. A retry follows the original parent. It uses the current model and agent configuration, so results can differ. A local UUID identifies a record. It does not authenticate a remote author.

The model draws on [A2A task and context semantics](https://a2a-protocol.org/latest/specification/), [Codync groups](https://github.com/leepokai/Codync/blob/main/docs/features/groups-and-replies.md) and [OpenBot shared conversations](https://github.com/CopilotKit/OpenBot/blob/main/docs/architecture.md). Tact does not implement A2A network interoperability.

## Keep credentials and data separate

[Profiles.swift](../App/Core/Profiles.swift) manages local identities. [Workspace.swift](../App/Core/Workspace.swift) persists conversation state. [Provider.swift](../App/Core/Providers/Provider.swift) scopes Keychain accounts to the profile and endpoint. Browser stores use profile, agent or bot identifiers. [BrowserStore](../App/Core/BrowserStore.swift) maps the original profile’s reserved identifier to a stable browser UUID for both navigation and cache removal.

[Identity](../App/Core/Identities/Identity.swift) binds each UUID to an agent or bot. Archive loading checks for collisions before [migrating workspace files](../App/Core/Identities/IdentityStorage.swift). Each profile contains separate Agents and Bots directories. Each owner has its own browser store. Reply links use the speaker’s store across direct chats, groups, channel history and Activity. The Library compass uses the profile store.

[ChatBot](../App/Core/Bots/ChatBot.swift) owns an independent identity. [Private sessions](../App/Core/Bots/BotSessions.swift) reuse the on-device chat loop, including tools, approvals and checkpoints. A channel route or a legacy bot flag without a private bot ID denotes an external conversation. A private branch retains its bot ID. A channel transcript cannot branch into private history.

[Codync](https://github.com/leepokai/Codync/blob/d31bb8aad5a29d1ee41fd31c689a087a6d166ae1/apps/ios/Views/BotListView.swift#L322-L349) informed creation and immediate chat navigation. [CopilotKit](https://github.com/CopilotKit/OpenBot/blob/b267acafb2f9aed9a8c8182c3fdb774f6b28ad63/mobile/app/bot.tsx) informed per-bot chat history. [OpenBot Hub](https://github.com/openbot-hub/openbot/blob/64f67abc536a03ab463204726852be4d787d9814/src/backend/channel-service.ts#L1701-L1730) informed mention routing.

Only [RunSummary.swift](../Shared/RunSummary.swift) crosses the widget boundary.

[Model selection](../App/Core/Conversations/ProviderSelection.swift) stores identity choices separately from endpoint credentials. The live catalog supplies capabilities where available. The [OpenAI model list](https://developers.openai.com/api/reference/resources/models/methods/list/) alone cannot determine reasoning support. The [Gemini catalog](https://ai.google.dev/api/models) supplies input limits. Tact keeps effort hidden on the [Anthropic compatibility route](https://platform.claude.com/docs/en/api/openai-sdk). Each saved turn retains the model, endpoint and optional reported usage. Interrupted streams can omit usage. See [streaming responses](https://developers.openai.com/api/docs/guides/streaming-responses).

[Compaction](../App/Core/Conversations/Compaction.swift) runs without tools. It replaces a prefix in the next request with user-level reference text only after a successful completion. Branches rebuild from the visible transcript. Photos use separate protected files keyed by UUID. The profile retains files referenced by any surviving branch. [Dictation](../App/Features/Chat/Input/LiveDictation.swift) uses [Apple’s live speech capture](https://developer.apple.com/documentation/speech/recognizing-speech-in-live-audio) and revises the active draft inline.

[Remote tools](../App/Core/Plugins/MCPClient.swift) implement a subset of [MCP 2026-07-28](https://modelcontextprotocol.io/specification/2026-07-28/changelog) over HTTPS. Discovery accepts bounded object schemas and skips header extensions. Calls accept text and structured results. Credentials bind to the profile, owner, server ID and exact endpoint. Changing accounts invalidates old grants. Calls with unknown outcomes stop the turn. A separate [SSH transport](../App/Core/SSH/SSHCommand.swift) uses [Apple SwiftNIO SSH](https://github.com/apple/swift-nio-ssh) to run one command per connection. SSH authentication stays in memory for the current profile and owner. The optional [jump host](../App/Core/SSH/SSHJump.swift) forwards only to the configured target. This does not provide a device VPN or per-process network isolation. No model receives SSH credentials as tool arguments.

Keep transcripts out of diagnostics. User-supplied prompts and model output may contain sensitive text. Protect the archive even if a provider is disconnected.

## Prepare Linux images

The Settings system catalog searches Docker Hub’s official-image endpoint at runtime. Repository names and descriptions come from the response; there is no compiled-in distro-name list. The user can save a public repository from Docker Hub or GHCR when it is not discoverable through Docker Hub search. Each source resolves its current tags when opened.

[`RegistryImageSource.swift`](../App/Core/Systems/RegistryImageSource.swift) stores user-selected registry sources in the active profile. [`OperatingSystemCatalog.swift`](../App/Core/Systems/OperatingSystemCatalog.swift) fetches repository metadata. [RegistryVersionCatalog.swift](../App/Core/Systems/RegistryVersionCatalog.swift) retrieves and sorts version tags. [`OCIImageArchive.swift`](../App/Core/Systems/OCIImageArchive.swift) writes the selected manifest, config and verified layer blobs into a standard OCI image layout archive. It checks each descriptor size and SHA-256 digest, caps a download at 8 GB, and checks free storage before writing.

An OCI archive is a portable image package. It is not a booted Linux system or an iPhone VM. OCI execution requires a compatible host. The [local interpreter](Images.md#local-linux) accepts a separate RV32IMA kernel image. [Host jobs](HostJobs.md) use the existing SSH transport and a separate macOS worker.

[Concurrent replies](../App/Core/Conversations/ParallelReply.swift) share the profile’s main actor. Each conversation has its own tool checkpoint, progress and retry state. [Pending reviews](../App/Core/Tools/PendingReview.swift) resolve by action ID, including on cancellation. A second task cannot use the same identity’s tools concurrently.

## JIT-free extension boundary

Tact targets a signed client that needs no JIT entitlement. SwiftUI draws validated shapes. Remote MCP tools describe capabilities as data. SSH and container processes run on the selected server. Adding a remote tool or drawing does not change the app binary. Native extensions and changes to the bundled compiler require a newly signed build.

[Apple’s runtime security overview](https://support.apple.com/guide/security/security-of-runtime-process-sec15bfe098e/web) describes executable memory restrictions. [LiveContainer’s standalone setup](https://github.com/LiveContainer/livecontainer.github.io/blob/main/docs/installation/standalone.md) still requires signing guest applications in JIT-less mode. Keep guest IPA launching outside Tact. Avoid storing signing identities alongside chat credentials.

[OMP’s loop](https://github.com/can1357/oh-my-pi/blob/main/packages/agent/src/agent-loop.ts) distinguishes steering and bounded retries. [Codex turn orchestration](https://github.com/openai/codex/blob/main/codex-rs/core/src/session/turn.rs) separates tool discovery and execution. [OpenCode policies](https://github.com/anomalyco/opencode/blob/dev/packages/core/src/permission/policy.ts) distinguish explicit grants. Tact keeps approval, limits, credential storage and recovery inside the client. The 24-action parent limit is a Tact design choice. A queued message begins a subsequent turn.
