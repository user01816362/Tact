---
title: "Conversations and agents"
date: 2026-12-26
last_updated: 2026-12-27
version: 1.0.0
status: development
audience: [users]
---

# Conversations and agents

> **BLUF:** Use Chat for direct requests and Bots for shared discussions. Choose who should answer and how many rounds to allow before sending. Group members see the conversation branch you select.

**Contents**

- [Choose a model](#choose-a-model)
- [Work in a direct chat](#work-in-a-direct-chat)
- [Set tool access](#set-tool-access)
- [Run a discussion](#run-a-discussion)
- [Manage connections](#manage-connections)

## Choose a model

The presets use Chat Completions compatibility endpoints. Model availability and tool support vary by account. If **Find models** fails, enter a model ID from the provider. An HTTP 401 usually means the key needs attention. If a model rejects a tool request, try **Chat only** in a new conversation.

## Work in a direct chat

- In **New chat**, tap the agent name to switch agents. The model name opens provider settings. New chats use the latest saved agent settings. A draft stays in memory for the selected agent or conversation until it is sent, deleted or the app exits.
- Choose **Add attachment** below the message field to insert plain text, source, JSON or a PDF with selectable text. Review the draft before sending. The file limit is 4 MiB and extracted text must fit in 64,000 UTF-8 bytes.
- Open a prompt’s menu and choose **Edit in new chat** or **Try again in new chat**. The new conversation copies earlier turns. The original remains in History.
- Open **Conversation history** from Chat’s overflow menu. Search by agent name, prompt or answer. Open **Activity** to revisit a run. A stopped or failed answer stays visible and is skipped when preparing future context.
- Scroll up to read an earlier answer. Use **Jump to latest** to return to the end. Open an HTTPS link in the active profile’s browser. Copy a complete reply using the button beside the agent’s name.
- Replies can include headings, numbered or bulleted lists, task checkboxes, quotes and pipe tables. Use at least three dashes per table separator. Tables larger than 12 columns or 100 data rows remain text. Checkboxes display the author’s report and cannot change a task.
- If a compatible provider does not support streaming with tools, turn off **Stream agent responses** in **Provider and model**.
- Tact shows a retry timer for short, temporary failures. Stop cancels a pending wait. If a request may have reached the provider, automatic retries stop. Check [recovery behavior](Recovery.md) before sending it again.
- Choose **Retry** to replace a partial response in the same chat. After a completed tool batch, **Resume** retries just the pending model request. The saved exchange can contain file contents and memory. Use **Discard** to remove the recovery data while keeping the visible transcript.
- Ask for a fenced `chart` block containing a JSON object such as `{"Mon":3,"Tue":5}`. Tact displays up to 24 numeric entries as bars. Other fenced blocks display as copyable text.

## Set tool access

Create or edit an agent under **Agents**. Choose an icon and color, or keep the name’s initials. The same mark identifies the agent in group discussions and bot connections. You can turn individual tools off. A conversation keeps the original instructions. Tightening access also restricts existing chats. Open a new chat for newly granted tools.

**Table 1. Choose the authority for a direct conversation.**

| Setting | Effect |
| --- | --- |
| Chat only | Streams text without tools. |
| Ask each time | Displays each operation and its arguments. Denial returns a refusal to the model. |
| YOLO | Allows the registered tools automatically, including file replacement, memory updates and additional model calls. |

Agents can list, read and replace text files in their own folder. Each write accepts up to 64 KiB. Memory occupies `memory.md`. Tool results go to the selected provider. Delegation permits one batch of up to three independent requests per turn. Each child receives its assignment and has no tools.

Expand the action count above a reply to see what ran. Permission and outcome are recorded separately. A failed write can be allowed. **Memory updated** appears only after the file write succeeds. Each delegated assignment has a separate outcome. If one assignment fails, the parent receives the other results in assignment order along with a short failure message. Tact stores up to 100 characters of each assignment in the conversation. Older entries retain their original event text.

## Run a discussion

1. Create two to six agents with distinct instructions. For example, ask one to propose a plan and another to identify omissions.
2. Open **Bots → Create group**, name the group and select members.
3. Choose one recipient or **Everyone**. One round gives each selected member a turn in the order shown. Three rounds with six members can make 18 provider requests. Group turns use text only.
4. Open a message menu. **Reply** selects its branch. **Regenerate** asks the same agent to answer the original parent again. **Open task** shows all messages for that request. **Message details** shows identifiers and the recorded model. Tap the quoted parent to return to it.

## Manage connections

Open a bot conversation in **Bots** to read its incoming request and response. To set up a listener, open **Bots → Connections** and choose an agent. Use a dedicated account for a foreground listener. Configure the allowed sender and optional group. Replies can be visible to the whole group. The listener reuses a thread for the same agent, account, sender, chat and provider endpoint within a profile. A busy profile queues the current message in memory. Leaving the listener stops polling. The listener sends long replies in up to eight parts. A longer reply stays in the transcript for manual copying. If delivery is unconfirmed, check the recipient’s chat before resending. Only fully sent replies return to the model as conversation history. A connection may consume updates intended for other clients.

See [group routing](../App/Core/Conversations/GroupRun.swift) and [tool execution](../App/Core/Tools/AgentRun.swift) for the implementation.
