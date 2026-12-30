---
title: "Agent and bot profile review"
date: 2026-12-28
last_updated: 2026-12-30
version: 1.0.0
status: development
audience: [engineering, design]
---

# Agent and bot profile review

> **BLUF:** A user can inspect an identity without starting a conversation. The agent chooser and bot inbox have different entry points. Both lead to a native settings list, scoped to one identity.

**Contents**

- [Compare the interaction models](#compare-the-interaction-models)
- [Check isolation](#check-isolation)
- [Track remaining work](#track-remaining-work)

## Compare the interaction models

**Table 1. Source review and product decisions on 28 December 2026.**

| Evidence | Tact behavior |
| --- | --- |
| OpenCode’s [agent selection dialog](https://github.com/anomalyco/opencode/blob/fb19bf99915d8539e9d84ffd37a626666b3b8201/packages/tui/src/component/dialog-agent.tsx) searches names and shows a description and the current choice. Its [agent configuration](https://opencode.ai/docs/agents/) defines prompt, model and permission fields. | The Chat title opens the agent chooser. The optional role describes an agent in search results. Instructions remain private to the editor and the selected model. |
| [CopilotKit OpenBot](https://github.com/CopilotKit/openbot/blob/777f7afc8bb81e52672a48fedbc07bd3420e46f4/app/src/components/bot-profile/bot-tabs.tsx) separates an overview, settings, instructions and proactive work. [OpenBot Hub](https://github.com/openbot-hub/openbot/blob/3db3f8d0dcf0a5531363eae01adff871fbb55096/apps/mobile/src/features/agents/components/agent-information.tsx) scopes usage, files and memories to an identity. | The private chat title opens the bot’s settings. Individual rows lead to editors, provider selection, access rules, usage, files and plugins. Pausing is a bot action. |
| Zoes provides [approval feedback](https://github.com/usezoes/zoes/blob/d9211fa1edd5d17204b6f74dc57d23432845ccd2/packages/ios/Packages/ZoesKit/Sources/FeatureChat/PermissionSheet.swift) and a [child agent map](https://github.com/usezoes/zoes/blob/d9211fa1edd5d17204b6f74dc57d23432845ccd2/packages/ios/Packages/ZoesKit/Sources/FeatureChat/AgentMapSheet.swift). | The approval sheet identifies the owner and accepts optional denial feedback. A reason removes the approval action. Child requests appear under tool activity. |

## Check isolation

1. Create an agent and copy its appearance and instructions into a bot. Confirm that editing either profile leaves the other unchanged.
2. Write different memory files for each identity. Open a reply link as each identity and compare browser sessions. Check that Library retains its own session.
3. Open **Chats and usage** on each profile. Check that direct history and channel history are distinct. Group invitations must resolve only to bot IDs.
4. Reopen an earlier archive. Verify that the bot’s original files are readable, the source agent’s folder is unchanged and overlapping IDs are rejected.

The [simulator scenario](../Scripts/Checks/Simulator/IdentityScenario.swift) checks migration, ownership, group routing and profile edits. Manual browser checks require signed-in test accounts.

## Track remaining work

- A profile owns its provider accounts and can run one main task plus two private replies for distinct identities. Identities choose among those accounts. They share the app sandbox.
- Delegation supports bounded child requests. Persistent child sessions, a navigable task tree and isolated Git worktrees require additional runtime support.
- Group discussions allow model replies only. A bot can request tools in private and connected conversations. Persistent schedules and unattended deployments remain in the [product plan](ProductPlan.md).
- Remote connections support compatible HTTPS tools. Provider account sign-in, interactive server terminals and operating system execution remain separate release criteria.
