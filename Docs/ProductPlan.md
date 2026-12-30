---
title: "Tact product plan"
date: 2026-12-26
last_updated: 2026-12-30
version: 1.0.0
status: development
audience: [product, design, engineering]
---

# Tact product plan

> **BLUF:** Tact 1.0 is a native iOS control room for AI work. Private chats can execute individual commands on a configured SSH server or its running Docker container. Long-running agents, bot deployments, local OS boot and persistent unattended browsing remain open.

**Contents**

- [Product contract](#product-contract)
- [Implementation status](#implementation-status)
- [Navigation and user flow](#navigation-and-user-flow)
- [Core records and trust](#core-records-and-trust)
- [1.0 implementation gates](#10-implementation-gates)
- [Visual identity](#visual-identity)
- [Release evidence](#release-evidence)
- [Research basis](#research-basis)

## Product contract

The iOS app owns conversation, account and host setup, review, notification, and artifact browsing. A paired or remote host owns persistent work and operating-system execution. The app must show the host and its trust state whenever an action depends on that host.

| Capability | iPhone/iPad client | Paired or remote host |
| --- | --- | --- |
| Chat and provider selection | Native conversation, streaming, history, and account UI | Optional model gateway |
| Agent work | Configure agent, inspect run, approve, stop, and open results | Execute scoped tools and persist long-running runs |
| Bot deployments | Create configuration, view status, inspect conversations, and revoke | Run schedules, connector polling/webhooks, and persistent sessions |
| Browser | Browse and authenticate in a user-facing native surface | Separate isolated browser when the agent must control or retain a session |
| Files and builds | User-selected files, review, edit, import, export, and artifact preview | Repository indexing, shell tools, large builds, and host-only workspaces |
| Other operating systems | Discover sources, inspect compatibility, and transfer artifacts | Start a compatible container, userspace, or virtual machine |
| Firmware and IPA work | Read-only metadata and bounded local inspection | Heavy analysis, tool execution, and generated reports |

There is no static operating-system distribution list. Source names, descriptions, versions, and compatibility data must come from the selected provider or from a source the user adds. A registry image is an artifact; it is not an installed or booted operating system. The current image feature discovers Docker Hub repositories, fetches Docker Hub/GHCR tags, and exports verified Linux ARM64 OCI archives. It does not connect those archives to a runtime.

“YOLO” is a permission policy, not an execution boundary. A client-side setting cannot sandbox shell, file, or network access. The runtime must enforce resource scopes and must stop if it cannot establish the requested isolation or policy.

## Implementation status

| Area | Available in the client | Remaining work for 1.0 |
| --- | --- | --- |
| Conversations | Streaming, [request recovery](Recovery.md), photos, files, live dictation, voice selection, spoken replies, summary controls, token reports, branches, Markdown, charts and drafts | Device validation of speech and opt-in automatic sending |
| Agents | Instructions, symbols, colors, scoped files, memory, per-tool controls, per-call approval, saved progress and bounded text delegation | Independent child lifecycles and enforced resource policies |
| Bots | Private chats, independent memory, model overrides, optional channels, group inboxes, delivery receipts, mentions, replies and retries | Persistent deployments with triggers |
| Activity | Local run details, task IDs, filters, local notifications and widget snapshots | Verified host identity, reconnect and durable events |
| Accounts | Local profiles, named HTTPS providers, Keychain, live discovery and per-identity choices | Supported provider sign-in flows |
| Storage | Per-agent usage, preview, export, cache cleanup and history deletion | External folders, quotas and recovery |
| Systems | Live repository search, tags, file URLs, catalogs, verified imports and OCI archive export | Compatible execution runtime |
| Developer tools | GitHub feeds, issues and draft pull requests, SSH commands, jump hosts, Swift file editor and Studio syntax checks, ARM64 object export and reviewed hosted workflows | Device validation, source diagnostics, app linking and packaging |

## Navigation and user flow

Keep **Chat**, **Agents**, **Bots**, **Activity** and **Library** available from the tab bar or sidebar. The profile menu lives in Settings.

### First-run path

1. Create or select a profile.
2. Configure a model provider through its supported sign-in flow, API key, or custom endpoint.
3. Pair a host or choose a supported remote runtime. Show the host identity, capabilities, approval policy, and last connection state.
4. Create an agent with instructions, provider/model preference, scoped tools, memory, and an optional user-selected symbol or avatar.
5. Start a chat. Keep the text field, attachment, microphone, permission state, and Send/Stop actions distinct.

The client can still provide foreground chat without a host. It must show which actions are unavailable while disconnected; it must not quietly fall back to broader on-device execution.

### Daily work

| Destination | Primary flow |
| --- | --- |
| **Chat** | Choose agent/model → compose text or visible live dictation → review attachments/transcript → send → inspect streamed response and tool events → approve or deny a scoped action → open output or continue the thread. Auto-send is opt-in, delayed, editable, and cancelable. |
| **Agents** | Create or select a profile → set instructions, provider, tools, memory, and workspace → start a conversation or inspect that agent’s runs. Agent identity is separate from its deployment. |
| **Bots** | Create a bot → open a private chat → start threads, manage memory, pause or configure optional channels in its settings. Groups show each participant and child run in sequence. |
| **Activity** | Filter queued, running, waiting for approval, completed, failed, canceled, and disconnected work → open a run → inspect events, child agents, approvals, diffs, logs, and artifacts → resume only when the runtime confirms the prior state. |
| **Library** | Browse profile files, selected workspaces, imports, and generated artifacts → inspect, preview, share, or delete. Keep registry image discovery under the **Operating systems** section in profile and storage settings. |

Settings should remain sectioned: Profile, Providers, Connections and hosts, Agents and bots, Operating systems, Notifications, and Storage. Each section opens a focused screen with its own settings instead of placing every control on the parent form.

## Core records and trust

Keep these records distinct and profile-scoped. Existing local types can migrate into this shape without changing the user’s conversation history.

| Record | Owns |
| --- | --- |
| `AgentProfile` | Instructions, provider/model preference, tool policy, memory namespace, and optional identity mark |
| `BotDeployment` | Agent profile, host, connector, trigger, deployment memory scope, credentials reference, and lifecycle |
| `Run` | Stable ID, profile, agent/deployment, host, parent run, status, start/finish time, and reconnect cursor |
| `RunEvent` | Ordered event ID, source identity, timestamp, request/result, policy decision, and content redaction metadata |
| `Approval` | Requested operation, exact resource, effect, lifetime, effective policy, and user decision |
| `Artifact` | Run ID, type, URI, size, digest, and export/read permissions |
| `Connector` | Provider-specific sign-in, secret reference, scopes, connection state, and revocation |

The app’s local UUIDs identify records; they do not authenticate a host or author. A connected runtime needs device/host key verification and authenticated transport. Store auditable run events with stable IDs and a reconnect cursor. Preserve event provenance and artifact hashes. Do not describe records as signed until the client verifies a signature from a trusted runtime key.

The runtime applies default-deny policy to individual tools and resources. Every child run inherits or narrows parent authority, has bounded time/token/concurrency budgets, and reports its own status and artifact references. Approval applies to a named operation, resource, and lifetime; it does not grant a bot permanent broad access.

## 1.0 implementation gates

Complete these gates before calling the requested full product 1.0. Current code provides a useful native baseline but does not pass the host, deployment, or durable-run gates.

### Gate 1 — Runtime protocol and pairing

- Define versioned host capabilities and authenticated pairing, device grants, revoke, reconnect, and host health.
- Support create/resume/cancel run, event streaming with a durable cursor, approval request/decision, and artifact listing/transfer.
- Enforce tools, filesystem scope, network scope, and isolation on the host; fail closed when enforcement is missing.
- Test reconnect and idempotency so a lost connection cannot repeat external writes.

### Gate 2 — Agent tools, policy, and delegation

- Extend the local per-tool controls with host-enforced resource scopes for reading, writing, execution and network access. Retain the explicit automatic mode.
- Store typed tool calls/results and approval events; do not flatten tool activity into display-only strings.
- Persist child runs with parent IDs, progress, bounded concurrency, effective policy, result schema, and artifact links.
- Use a worktree/container/VM boundary on the host for code-changing work. A prompt instruction or SwiftUI toggle is not isolation.

### Gate 3 — Providers, connectors, and bots

- Add separate provider adapters and supported official sign-in flows alongside API-key and compatible custom endpoint setup. Discover models from the provider; allow user-entered IDs when discovery is unavailable.
- Store secrets in Keychain on-device or in an explicitly trusted host vault. Show granted scopes and revocation.
- Persist `BotDeployment` separately from the agent and its conversations. Move background connector work to the host; keep foreground polling visibly labeled as foreground-only until then.
- Support pause, resume, reconnect, approvals, per-deployment memory, group routing, bot-to-bot event identity, and revocation.

### Gate 4 — Chat, voice, and native system surfaces

- Add user-started iOS 27 live speech recognition with visible partial text, edit/cancel, and a reversible smart-send delay.
- Keep provider/model selection and run permissions discoverable without placing secondary buttons inside the text field.
- Add narrow App Intents for opening a conversation or artifact, starting a named run, stopping a run, and opening an approval. Keep full history in Activity.
- Use the widget for a concise run/approval summary. Show staleness and rely on notifications or runtime push for changes; do not promise continuous widget refresh.

### Gate 5 — Workspaces, browser, and storage

- Private chats can now open a page on one approved origin and return its title. Activity shows the live page. Keep this foreground flow distinct from an unattended persistent browser. Connect the latter only through the host protocol.
- Add user-selected external folder access with revocable security-scoped URLs/bookmarks and clear permission state.
- Add storage accounting for conversations, memory, browser data, artifacts, and downloaded images; support export, per-category cleanup, quotas, and recovery checkpoints.
- Test profile switches during work so credentials, files, browser data, bot deployments, and history remain isolated.

### Gate 6 — OS images and technical inspection

- Keep the current dynamic registry discovery and direct archive/catalog source paths. Add arbitrary OCI registry hosts and provider-scoped credentials only behind explicit source trust and URL validation.
- Record artifact format, OS, architecture, kernel/runtime requirements, digest, and source metadata. Do not label a container image as an installable OS until a compatible runtime adapter accepts it.
- Decide separately whether Tact supports LinuxRunner-style userspace, Swipterm-style kernel boot, or host containers/VMs; these are distinct runtime contracts.
- Add bounded, read-only IPA metadata/binary inspection in the client. Keep installation and code execution out of the general app promise. Run heavy firmware and repository analysis as typed host jobs that return progress and artifacts.

### Gate 7 — Release and verification

- Keep iOS 27 as the deployment floor and build only on GitHub-hosted Xcode 27 Actions. Local `Scripts/check.sh` remains a fast syntax/YAML/whitespace check; it is not a type check or device test.
- Pin Actions to reviewed immutable revisions and automate update proposals. Keep write permission limited to publication jobs.
- Require a green Xcode archive job, artifact checksum, correct widget entitlements, schema-migration checks, and a physical-device pass for microphone and background/notification behavior.
- Review light/dark appearance, Dynamic Type, VoiceOver, RTL, keyboard, profile isolation, cancellation, and recovery on phone and iPad before a stable tag.

## Visual identity

The app icon uses a white geometric T on blue. The [archive script](../Scripts/archive.sh) resizes the source PNG to 1024×1024 on GitHub Actions before generating the Xcode project. Check the installed icon in each appearance before release.

Agents use a selected SF Symbol or initials and an accent color. Bots inherit the agent mark. The app icon stays out of the transcript.

Follow Apple’s [App Icon guidance](https://developer.apple.com/design/human-interface-guidelines/app-icons/): one simple recognizable mark, centered in an unmasked square, minimal fine detail, and consistent default/dark/tinted appearances. Check the icon at Home Screen size and in all supported icon appearances.

## Release evidence

Record the commit, workflow URL, run conclusion, artifact digest, device, signing/distribution channel, and observed behavior separately. A successful GitHub build proves the archive step completed; it does not prove device signing, host security, voice capture, or OS execution.

See [release operations](Releases.md), [interface design](Interface.md), and the current [release criteria](../plan.md).

## Research basis

- Fresh exact-name checks show **Tact is not a suitable public name**: the US and Saudi App Stores list apps with that exact title, an exact-name GitHub project is an AI coding agent, and `tact.com` / `tact.app` are registered. Keep Tact as the repository label only while choosing a replacement. Aqorune had fewer collisions in the previous screen, but trademark checks remain incomplete and it is not cleared.
- The complete research snapshot and validated batch results are kept in the local agent workspace and are not bundled in the public app repository.
- [Tact US App Store listing](https://apps.apple.com/us/app/tact/id6757102139), [Saudi App Store listing](https://apps.apple.com/sa/app/tact/id6757102139), [Tact Chat listing](https://apps.apple.com/us/app/tact-chat/id1594176938), [Tact AI coding agent repository](https://github.com/rust-infra/tact), [TON compiler repository](https://github.com/tact-lang/tact), [Verisign RDAP for tact.com](https://rdap.verisign.com/com/v1/domain/tact.com), and [Google Registry RDAP for tact.app](https://pubapi.registry.google/rdap/domain/tact.app).
- [Apple live speech recognition](https://developer.apple.com/documentation/speech/recognizing-speech-in-live-audio), [Background Tasks](https://developer.apple.com/documentation/backgroundtasks), [WidgetKit](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date), and [App Intents](https://developer.apple.com/documentation/appintents).
- [Apple app icons](https://developer.apple.com/design/human-interface-guidelines/app-icons/), [Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass), and [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/).
- Project comparisons covered LiveContainer, Swipterm, LinuxRunner, Appwright, ipsw, Codync, CopilotKit OpenBot, openbot-hub/openbot, Codex, OpenCode, and oh-my-pi. Product claims and licensing details remain bounded by the saved source notes; no upstream security audit was performed.
