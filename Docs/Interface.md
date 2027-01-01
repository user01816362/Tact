---
title: "Interface design"
date: 2026-12-26
last_updated: 2027-01-02
version: 1.0.0
status: development
audience: [design, engineering]
---

# Interface design

Tact uses native SwiftUI navigation, focused chat controls, and profile-scoped workspaces across iPhone and iPad.

**Scope:** `App/Design/` and `App/Features/`
**Platform:** iOS and iPadOS 27+
**Review date:** 2027-01-01

**Contents**

- [0. Executive summary](#0-executive-summary)
- [1. Navigation map](#1-navigation-map)
- [2. Screen structure](#2-screen-structure)
- [3. Visual and interaction rules](#3-visual-and-interaction-rules)
- [4. Implementation map](#4-implementation-map)
- [5. Verification](#5-verification)
- [Glossary](#glossary)
- [References](#references)

## 0. Executive summary

> **BLUF:** Five top-level destinations keep Chat, Agents, Bots, Activity and Library reachable. Settings contains the profile menu. Chat, private bot conversations and groups share one row of Liquid Glass controls. Content uses native lists, forms, typography and semantic colors.[^glass][^tabs]

## 1. Navigation map

The tab view adapts to a sidebar when the available context supports it. Each destination owns a navigation stack, and deeper workspaces remain in the destination where they started.[^tabs][^swiftui]

```mermaid
accTitle: Tact screen navigation
accDescr: Five primary tabs lead to focused agent, group, browser, source and settings screens.
flowchart TD
    CH --> C[Settings]
    C --> B[Switch profile]
    C --> P[Manage profiles]
    C --> M[Provider and model]
    C --> N[Notifications]
    C --> S[Storage and usage]
    T[Adaptive tab view] --> CH[Chat]
    T --> AG[Agents]
    T --> BO[Bots]
    T --> AC[Activity]
    T --> LI[Library]
    CH --> H[Conversation history]
    AG --> AW[Agent files and browser]
    BO --> G[Group conversation]
    BT --> G
    G --> GE[Edit members]
    G --> GR[Choose speakers and rounds]
    BO --> BT[Private bot chat]
    BT --> BH[Bot chat history]
    BT --> BS[Bot settings]
    BS --> CN[Optional channels]
    LI --> C
    AC --> R[Run details]
    C --> OS[Operating systems]
```

*Figure 1. Main destinations and their deeper tasks.*

| Destination | Main task | Secondary actions |
|---|---|---|
| Chat | Compose and follow a direct conversation | History, provider and model, new chat, message actions |
| Agents | Start or configure an agent | Files, memory, browser and connections |
| Bots | Open a bot or group chat | Create a bot, open history, configure tools or channels |
| Activity | Inspect the selected run or group task | Filter recent work by agent, bot or group |
| Library | Browse local files and the web | Import, preview, delete and export files |

## 2. Screen structure

### Chat

A new chat shows the current agent and model as controls. A saved chat uses the agent name as its title. In Tabs, History leads the toolbar. In Focus, the Workspace menu contains History. The title opens a searchable agent chooser. An info button opens the selected profile without starting a chat. New chat and the overflow menu sit at the trailing edge. This uses the iOS 27 toolbar APIs for pinned and secondary actions instead of placing every action beside the title.[^toolbar]

The transcript aligns prompts to the trailing side. Each answer identifies the agent. The shared renderer handles lists, quotes, tables, code and charts. The reader can scroll up during a reply and jump back to the latest text. New chat offers provider setup until a connection exists, then shows up to three recent agent conversations. The composer moves the model onto its own row at accessibility text sizes. During dictation, recording controls replace the model row.

Three source reviews informed these choices. [CopilotKit OpenBot’s mobile event handler](https://github.com/CopilotKit/OpenBot/blob/b267acafb2f9aed9a8c8182c3fdb774f6b28ad63/mobile/src/live-run.ts#L253-L296) distinguishes tool arguments from results. [OpenBot Hub’s memory changes](https://github.com/openbot-hub/openbot/blob/86b3ac94a3263c25f363758a10d8a48976f17b68/apps/mobile/src/features/chat/components/chat-memory-changes.tsx#L10-L35) distinguish writes from unchanged data. Tact records permission and execution separately and keeps previous event text readable. [Codync’s conversation list](https://github.com/leepokai/Codync/blob/743769b2524bec542bc1b86f3cb917b5bb637ad9/apps/ios/Kit/Sources/CodyncUI/Chat/ConversationList.swift#L36-L65) and [task destination](https://github.com/leepokai/Codync/blob/743769b2524bec542bc1b86f3cb917b5bb637ad9/apps/ios/Kit/Sources/CodyncUI/Chat/ChatView.swift#L199-L202) informed the reading controls and the group task link. Tact still lacks durable host tasks, resuming an approval after relaunch and cross-device unread positions.

The shared [message bar](../App/Design/MessageControls.swift) uses a [Liquid Glass container](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views) in a bottom safe area bar. The multiline field grows upward between circular leading and trailing actions. Automatic tool access stays visible above the bar. Stop appears only for the run in this conversation. If another conversation is running, a clock button opens Activity. The row above the field holds model selection, supported effort levels, plugins and context. Provider credentials live in Settings. The plus menu opens Files, Photos, Camera, dictation or plugins. A toolbar compass opens the browser from Library or an identity workspace. The file list stays dedicated to files. This follows Apple’s guidance to use text views for longer passages and make each control’s purpose clear.[^text]

### System images

The operating system screen begins with a live official-image search; repository names and descriptions come from the provider response. Each result opens a registry-backed version menu, then download progress and export controls. Saved registry sources and direct archive/catalog sources remain in separate sections. The current catalog downloads verified OCI images; it does not install or boot an operating system.

Open the catalog from the **Operating systems** section in profile and storage settings. This keeps source and version controls together instead of adding a systems destination to Library.

### Agent and group workspaces

Agent rows start chats and have a separate profile button. Tap a bot’s name in a private chat to reach its profile. The [profile design review](IdentityReview.md) explains the field order and the differences between agents and bots. The inbox places pinned bots and groups first, then orders conversations by recent activity. Overlapping member marks distinguish groups. The leading toolbar button creates a group. The trailing button creates a bot. Message search opens the matched thread and scrolls to the saved message ID.

Tap a group title to edit the membership. Swipe right on a message or use its menu to reply. Show a quote only for an explicit reply or regeneration. The group button on the shared Liquid Glass composer opens a sheet for selecting speakers and rounds. The draft keeps these choices and the reply target in memory while switching tabs. The names and estimated reply count appear before sending. A routing error disables Send and shows the reason.

Agent rows, group messages and bot connections share [AgentMark](../App/Design/AgentMark.swift). The editor offers initials, eleven symbols and seven colors. Names remain visible. Each bot has its own history and settings. Connections are optional. Activity shows one entry per task and keeps the current run above filtered history.

### Languages and reading direction

Tact follows the app language selected in iOS Settings. English is the source language. Arabic uses right-to-left navigation and Arabic plural forms for reply, member, action and widget counts. The [app catalogs](../App/Localization/) and [widget catalogs](../Widget/Localization/) include separate property list translations for the local network prompt and widget name.[^localization]

Keep user names, original messages, file names, URLs and model IDs unchanged. Store stable state values in the archive and translate them when displaying them. Use system leading and trailing alignment. Keep Swift source and code snippets left-to-right.[^rtl]

### Profile, provider and storage settings

Profile selection lives in Settings. Open Settings from Chat’s overflow menu, the Focus menu or Library. Settings opens separate screens for profile management, provider and model, dictation, operating systems, developer tools, notifications, and storage and usage. The operating system row opens its own catalog screen with distribution, version, source and download controls. Provider settings separate endpoint credentials from model discovery. See [provider sign-in](ProviderAuth.md) for browser return, device codes and proxy account controls. Tool approval displays the requesting identity, ID, action and arguments. Entering a reason replaces the normal decisions with **Deny with feedback**.

## 3. Visual and interaction rules

1. Keep Liquid Glass in the navigation and control layer. Use system backgrounds and materials in content; do not wrap ordinary text in repeated glass cards.[^glass]
2. Use semantic system colors and native control styles so light and dark appearance follow iOS. Do not force one appearance for the app.
3. Use `List` and `Form` for management screens, and reserve custom surfaces for conversation messages and the composer.
4. Keep labels visible for consequential actions. Icon-only controls have accessibility labels. Use status text and symbols together; do not communicate state through color alone.
5. Bound reading columns on iPad while allowing lists, forms and navigation to adapt to the window. Use the current window size. The archive check verifies all four iPad orientations.[^resize]
6. Keep routine state changes immediate. Use movement only when it explains a state change, and preserve the system’s reduced-motion behavior.
7. Avoid decorative gradients, repeated cards and generic assistant artwork. Use the message, agent, file or system symbol that matches the task.

## 4. Implementation map

| Concern | Source |
|---|---|
| Shared width and profile controls | [`TactComponents.swift`](../App/Design/TactComponents.swift) |
| Tab and presentation structure | [`WorkspaceView.swift`](../App/WorkspaceView.swift) |
| Chat transcript and history | [`ChatView.swift`](../App/Features/Chat/ChatView.swift) |
| Chat entry and attachments | [`ChatComposer.swift`](../App/Features/Chat/ChatComposer.swift) |
| Markdown, code and chart replies | [`ReplyView.swift`](../App/Features/Rendering/ReplyView.swift) |
| Groups and message actions | [`GroupChat.swift`](../App/Features/Groups/GroupChat.swift) |
| Profiles and storage | [`ProfileSettings.swift`](../App/Features/Profiles/ProfileSettings.swift) |
| Operating system catalog | [`OperatingSystemCatalog.swift`](../App/Core/Systems/OperatingSystemCatalog.swift) |
| Verified OCI image download | [`OCIImageArchive.swift`](../App/Core/Systems/OCIImageArchive.swift) |

## 5. Verification

The [offline scenarios](../Scripts/Checks/Simulator/verify.sh) are optional test fixtures for a disposable GitHub Actions checkout with XcodeGen installed. They exercise identity isolation, bot recovery, provider selection and group routing. The release workflows skip the simulator.

The [catalog check](../Scripts/check-localizations.py) validates plural branches, translated placeholders and selected literal UI labels. Archive checks read the translated resources from the app and extension bundles.

Run [`Scripts/check.sh`](../Scripts/check.sh) for Swift parser, per-target filename, workflow YAML and whitespace checks. GitHub Actions type-checks and archives the app. Device rendering requires a separate review, and a parser pass does not verify visual spacing, Dynamic Type, VoiceOver order or runtime presentation behavior. Review those states on iPhone and iPad before release.

## Glossary

| Term | Meaning |
|---|---|
| Liquid Glass | Apple’s material for navigation and controls in the system’s top interface layer. |
| Semantic color | A system color that adapts to appearance, contrast and platform context. |
| Sidebar-adaptable tab view | A tab interface that can present as a sidebar in a suitable window context. |

## References

[^glass]: Apple, [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) and [Materials](https://developer.apple.com/design/human-interface-guidelines/materials), accessed 2026-12-26.
[^tabs]: Apple, [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars), accessed 2026-12-26.
[^swiftui]: Apple, [What’s new in SwiftUI](https://developer.apple.com/wwdc26/guides/swiftui/), accessed 2026-12-26.
[^toolbar]: Apple, [ToolbarOverflowMenu](https://developer.apple.com/documentation/swiftui/toolbaroverflowmenu) and [SwiftUI toolbar updates](https://developer.apple.com/documentation/updates/swiftui), accessed 2026-12-26.
[^text]: Apple, [Text fields](https://developer.apple.com/design/human-interface-guidelines/text-fields) and [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons), accessed 2026-12-26.

[^resize]: Apple, [Supporting resizable scenes](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key), accessed 2026-12-27.

[^localization]: Apple, [Localizing and varying text with a string catalog](https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog), accessed 2026-12-28.
[^rtl]: Apple, [Right to left](https://developer.apple.com/design/human-interface-guidelines/right-to-left), accessed 2026-12-28.

## Identity editor

Choose **Icon** in an agent or bot profile. Search by English SF Symbol name or enter an exact newer name. The index comes from [SFSafeSymbols 7.0.0](https://github.com/SFSafeSymbols/SFSafeSymbols/tree/7.0.0) under its [MIT license](../App/Resources/SymbolNamesLicense.txt). iOS supplies the images. Initials remain available. Choose a preset or use the system color picker to save an opaque sRGB color. The selection ring and symbol use adaptive foreground colors.

## UpComputer comparison

The [iPhone beta](https://github.com/krl-gr/upcomputer#phone-apps-beta) connects to a computer. Its [published phone screens](https://github.com/krl-gr/upcomputer/blob/654b614ba576930413c4f5c1fb67689e1e9fce93/assets/readme/phone-apps.webp) show project and thread grouping, compact inline rendering, counted task queues and separate cost, token and limit views. The [mobile source](https://github.com/krl-gr/upcomputer/tree/654b614ba576930413c4f5c1fb67689e1e9fce93/apps/mobile-nitro) combines React Native with platform modules.

In Tact, retain the five native tabs. Group outstanding reviews, resumable tasks, inbox messages and expired schedules ahead of ordinary history. Limit history filters to recent entries. Open usage from Activity and keep provider credits separate from per-identity execution budgets. Never derive money or quota resets from token counts alone. Check these paths with VoiceOver, large text and Arabic layout on the next build. The comparison uses published screens and source code. It does not measure device performance.


## Compact navigation and task review

**Settings → Performance** is off by default. Enabling it subscribes once per app to [MetricManager](https://developer.apple.com/documentation/metrickit/metricmanager). Expand a day to see the available totals across profiles. CPU and GPU times are cumulative durations. Hitch time measures milliseconds lost per second of animation. Missing metrics and ratios without animation time stay hidden. Tact stores only the seven most recent summaries locally, uploads nothing and clears them when disabled.

**Settings → Chat layout** saves a choice per profile. Existing profiles open in Tabs. A native [segmented control](https://developer.apple.com/design/human-interface-guidelines/segmented-controls) selects one of two layouts. The illustration previews the control positions and the footer explains the change for VoiceOver users.

| Situation | Default route | Reason |
|---|---|---|
| Frequent switches between people, tools and files | Keep Tabs | Five destinations remain one tap away. |
| Long conversation on a narrow screen | Choose Focus, then open the leading Workspace menu for History, destinations and Settings | The tab bar gives its space back to messages. The title still opens identity selection. Plugins stay under the composer’s Add menu. |
| Private bot or group in Focus | Back returns to Bots | Preserves the navigation stack and the system back gesture. |
| Wide screen | Keep adaptive navigation | The sidebar can stay visible. |
| Another task needs approval | Tap the orange exclamation mark, choose a request and inspect its action | Review in place without replacing the active conversation or its draft. Review later leaves the request pending. |

[ChatGPT mobile](https://help.openai.com/en/articles/20001723-using-the-new-experience-in-the-chatgpt-mobile-app) groups history and settings in navigation. Tact also needs stable access to Activity and Library. The optional menu costs an extra tap, which is why Tabs remains the default. The menu follows system leading placement in both reading directions. [SwiftUI toolbar visibility](https://developer.apple.com/documentation/swiftui/view/toolbarvisibility(_:for:)) applies only inside compact conversations.

The previous automatic approval sheet could interrupt a different chat. [GitHub Copilot remote control](https://docs.github.com/en/copilot/concepts/agent-capabilities/agent-powered-workflows-and-operations/about-remote-control) illustrates why multiple review surfaces need a single decision per request. Tact resolves a request by ID once. A cancelled review closes. Explicit notification links still open review. The [Activity badge](https://developer.apple.com/design/human-interface-guidelines/tab-bars) counts only pending decisions. A pending request gets the pinned toolbar position because [high priority items can still overflow](https://nilcoalescing.com/blog/AdaptiveSwiftUIToolbarsInIOS27/).

The indicator covers local conversation runs across profiles on tab roots and chat screens. Approval takes priority over running work. Otherwise the latest result appears for 12 seconds. A green check indicates completion, a stop icon indicates interruption or cancellation and a warning indicates an unsuccessful or uncertain result. The sheet retains recent task IDs until dismissal. Open Other profiles to inspect a different workspace or decide a request in place. Opening a conversation explicitly switches to its profile.

Agent and bot history rows identify running conversations and pending approvals. Delete is unavailable during both primary and parallel runs. The model and effort controls lock for a working identity across all its conversations, including group participation. A different identity can still choose a model. Shared provider updates retain their separate restrictions.

### Device review

1. Open an existing profile, select Focus and relaunch. Switch profiles and confirm independent preferences. Rotate or resize, then check that leaving a chat restores navigation.
2. Type a draft in Chat while two bots request approval. Confirm the draft stays visible. Decide one request, defer the second, then cancel it while review is open. Confirm the badge clears and the draft survives.
3. Check Arabic, large Dynamic Type, VoiceOver and increased contrast. Confirm the leading menu mirrors, Back remains reachable and status is understandable without color.
4. Finish a group round during a parallel reply. Open its details in the sheet, wait 12 seconds and return. Confirm the result stays accessible until dismissal and remains in Activity history.


## First use, history and activity

Follow the [identity guide](Brand.md) for the welcome screen and first draft. In Settings, Default agent appears when multiple agents exist. It applies to a fresh chat with no selected identity. Existing conversations keep their original agent.

History and private bot sessions use the same row menu. Pin keeps a conversation at the top. Favorites and folders filter the list. A new folder appears when a conversation moves into it and disappears when empty. These are labels within the current history. They never move files. Branches keep the folder and start without a pin or favorite.

Completed tool steps share a disclosure. Pending, failed and uncertain steps remain visible. Expand Details for the permission decision, action ID and timestamp.

Open Host jobs for an SSH connection to load the first snapshot. Activity shows separate retrieval and worker check times. A host can report a queued retry after a failed attempt. The counts can overlap. Each connection can use manual refresh, foreground refresh or [additional system-scheduled checks](HostJobs.md#refresh-and-alerts). A failed refresh preserves the previous counts with a warning. The computer icon indicates a report with active, queued or unsuccessful work, or a failed refresh. It makes no claim about current connectivity.

### Acceptance checks

- Run two profiles with identical agent names. Check the owning profile on each approval. Resolve only one and confirm the remaining badge and original draft.
- Disconnect a host while refreshing. Verify the old response cannot populate the replacement connection.
- File a chat with an Arabic folder name, pin it and favorite it. Relaunch, filter and branch. Confirm a different bot has an independent folder list.
- Inspect a mixed tool run. A declined action must stay visible with completed actions collapsed.


## Concurrent conversations and review

When another identity is working, the normal send arrow can start a text or photo reply in a new or completed private conversation. Use **Settings → Task execution** to allow zero to six additional replies per profile. Two is the default. Scheduled prompts share this capacity. Lowering the limit preserves current replies. Approvals and stops belong to the selected turn. Active group speakers, paused bots, existing queues and context compaction restrict parallel sending. The clock opens the task sheet in place when sending is unavailable.

Use **Settings → Notifications → Include all profiles in the widget** to combine counts on this device. The default remains the current profile. The widget labels combined counts and shows the age of the stored snapshot. The Review approvals shortcut opens the exact request when only one is waiting in the current profile. Otherwise it opens the profile list in the task sheet for outstanding requests. Tapping an expired approval notification leaves the current workspace untouched.

In History, choose a folder in the filter menu. Its name becomes the screen title. Use Manage folder to rename it or move its chats to Unfiled. Changes apply to the entire selected folder, including chats hidden by search. Removing a folder preserves messages, files, favorites and pins.

### Regression checks on device

- Leave a bot working and start a new agent conversation. Send text and a photo from separate eligible agents, then stop just one parallel reply. Confirm both task indicators follow the right turns when Live Activities are enabled.
- Open Activity on an empty profile while a second profile needs approval. Verify the other profile is reachable. Check the widget before and after opting into combined counts.
- Keep Host jobs open during a refresh. Confirm an idle host leaves the toolbar, a failed refresh preserves the last check time and a changed host model invalidates a pending submission.
