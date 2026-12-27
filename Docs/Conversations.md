---
title: "Conversations and agents"
date: 2026-12-26
last_updated: 2026-12-27
version: 1.0.0
status: development
audience: [users]
---

# Conversations and agents

> **BLUF:** Use Chat for agent requests. Use Bots for private bot chats and group discussions. Choose who should answer and how many rounds to allow before sending. Group members see the conversation branch you select.

**Contents**

- [Choose a model](#choose-a-model)
- [Work in a direct chat](#work-in-a-direct-chat)
- [Set tool access](#set-tool-access)
- [Chat with a bot](#chat-with-a-bot)
- [Run a discussion](#run-a-discussion)
- [Manage connections](#manage-connections)

## Choose a model

The presets use Chat Completions compatibility endpoints. Model availability and tool support vary by account. If **Find models** fails, enter a model ID from the provider. An HTTP 401 usually means the key needs attention. If a model rejects a tool request, try **Chat only** in a new conversation.

## Work in a direct chat

- In **New chat**, tap the agent name to switch agents. The model name opens provider settings. New chats use the latest saved agent settings. A draft stays in memory for the selected agent or conversation until it is sent, deleted or the app exits.
- Choose **Add attachment** beside the message field to insert plain text, source, JSON or a PDF with selectable text. Review the draft before sending. The file limit is 4 MiB and extracted text must fit in 64,000 UTF-8 bytes.
- Open a prompt’s menu and choose **Edit in new chat** or **Try again in new chat**. The new conversation copies earlier turns. The original remains in History.
- Open **History** at the top left of Chat. Search by agent name, prompt or answer. Open **Activity** to revisit a run. A stopped or failed answer stays visible and is skipped when preparing future context.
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

## Chat with a bot

Open **Bots → + → New bot**. Choose a name and instructions or start from an existing agent. The copy has its own ID, tool controls, browser data, memory and files. It does not inherit the original agent’s access. A model ID override applies only to the current provider endpoint. Select **Create** to open the first chat. Tact runs the conversation loop on iOS and sends requests to the selected provider. A messaging account and desktop are unnecessary.

- Tap a bot to return to its most recent chat. Tap **New chat** for a separate thread with the same bot. Tools can access the bot’s memory across threads when permitted.
- Select **Chat history** to find, open or delete a thread. Edit or retry a prompt from its menu to create a branch. Private messages stay out of channel delivery.
- Open **Bot settings** to edit instructions and permissions, manage files and memory or add an optional channel. Start a new chat to apply changed instructions.
- Swipe right on a bot to pin it. Swipe left to pause it. Pausing cancels ongoing work involving this bot, including a group round. Resume from its chat or settings.

## Run a discussion

1. Create two to six bots with distinct instructions. For example, ask one to propose a plan and another to identify omissions.
2. Open **Bots → + → New group**, name the group and select members.
3. Use the recipient menu to choose one bot or **Everyone**. In Everyone mode, start with one or more @names to narrow replies. An ambiguous name stops the send. Mentions select speakers. All participants can see the group transcript. One round gives each selected member a turn in the order shown. Three rounds with six members can make 18 provider requests. Group turns use text only.
4. Open a message menu. **Reply** selects its branch. **Regenerate** asks the same agent to answer the original parent again. **Open task** shows all messages for that request. **Message details** shows identifiers and the recorded model. Tap the quoted parent to return to it.

## Manage connections

Open a bot and choose **Bot settings → Channels**. Channel transcripts are separate from private chats and appear in **Channel history**. A channel shares its owner’s files, memory and tool permissions. Review them before connecting. Use a dedicated account for a foreground listener. Configure the allowed sender and optional group. In a group use a leading mention of an active account name, a reply to the connected account, or the command shown in settings. Replies can be visible to the whole group. The listener reuses a thread for the same identity, account, sender, chat, topic and provider endpoint within a profile. A busy profile queues the current message in memory. Listening continues across tabs and profile switches while Tact is active. Disconnect in Channels or pause the bot to stop it. iOS can suspend the listener in the background. Tokens stay in memory only. The listener sends long replies in up to eight parts. A longer reply stays in the transcript for manual copying. If delivery is unconfirmed, check the recipient’s chat before resending. Only fully sent replies return to the model as conversation history. An active connection can edit or remove a single-part reply, react to the source message or send a reply as a text file. Confirm the destination first. The original local transcript remains. Opt-in document reading accepts captioned UTF-8 text up to 64 KB. A connection may consume updates intended for other clients.

See [group routing](../App/Core/Conversations/GroupRun.swift) and [tool execution](../App/Core/Tools/AgentRun.swift) for the implementation.
