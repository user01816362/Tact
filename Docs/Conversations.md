---
title: "Conversations and agents"
date: 2026-12-26
last_updated: 2026-12-31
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

Messages scroll behind the individual composer controls in agent, bot and group chats. At the end of the conversation, the newest reply clears the message field. Tap the model above the message field to switch models for that agent or bot. The active provider opens first. Expand other providers to load their models. Search matches words in provider names, hosts, model IDs and display names across open lists. **More** opens detailed model settings and filters. **Add provider** opens connection setup. Accessibility text sizes use a sheet to leave room for larger controls.

In **Providers**, use **Sort providers** to order by recent use, newest, oldest or name. The setting belongs to the profile. The quick picker always pins the active provider. Existing connections without dates keep their relative order when tied. Changing sort order does not change the default provider.

Filter the fetched list by tools, images or reasoning effort. Combine search and capability with **Minimum context**. Each number is an inclusive token threshold from the live catalog. **Unknown** shows models without a reported positive context size. **All** includes them alongside known sizes.

Tact follows your iOS language preference. To switch between English and Arabic, open the Tact page under **Settings → Apps** and choose a language. Bot names, message content and model IDs stay as written.

When a profile has no account, choose **Add provider** in New chat. You can also tap **Choose model** above the message field. For a new account, select a service or **Custom provider**, name the connection, enter an HTTPS base URL or chat endpoint and supply the API key. Tap **Verify** to fetch the live catalog. This checks catalog access without sending a chat. If the model field is empty, Tact suggests the first model reporting tool support or the first ID alphabetically. Review the ID, then tap **Save** or **Choose model**. You can also save offline with a valid HTTPS address, key and manually entered model ID. Tap a saved connection to set the profile default. Its info button edits the connection. Changing the address clears the key in the editor.

For an individual agent or bot, tap the model above the field, choose a saved provider, select a model and tap **Use model**. This selection also follows the speaker into groups. **Use profile default** clears the override. Switching endpoints can send existing conversation text to another service.

The Hugging Face preset uses the [inference router catalog](https://huggingface.co/docs/inference-providers/en/hub-api) and supports a token or [device authorization](https://huggingface.co/docs/hub/oauth). Register a public device-flow client with inference-api access. Enter only its client ID. Review permissions on huggingface.co, then return to Tact. Sign in again when the access token expires.

On the OpenRouter preset,  choose **Sign in with OpenRouter**. Use **Check key usage** to request the current [key report](https://openrouter.ai/docs/api/api-reference/api-keys/get-current-api-key), including usage outside Tact. Open the link in your browser, authorize Tact and paste the one-time code into the same sheet. Tact uses the [OpenRouter manual PKCE flow](https://openrouter.ai/docs/guides/overview/auth/oauth) and verifies the returned key. Save the provider to retain the key. Canceling setup does not revoke a key issued by OpenRouter. Manage issued keys in your provider account.

The presets use Chat Completions compatibility endpoints. Model availability and tool support vary by account. If **Verify** fails, enter a model ID from the provider. An HTTP 401 usually means the key needs attention. If a model rejects a tool request, try **Chat only** in a new conversation.

## Work in a direct chat

Use **Steer** during a tool run to add a text correction after the next completed tool batch. A correction does not cancel commands already approved. If the model finishes without another batch, the correction follows as a queued message. Stopping or opening the queue pauses delivery.

While the main task runs, open another completed private chat for a different agent or bot. Choose **Send now** for a text-only reply. Up to two extra replies can run concurrently. Stop each independently in its chat or Activity. Each reply can use its own permitted tools. Open Activity to review pending requests independently. Each identity can have one active task.

While a private reply runs, type a follow-up or add photos and tap **Queue**. You can also open another completed private conversation and queue a message there. The oldest eligible message across conversations goes next. Each conversation holds up to 20 messages. Stopping or failing a task pauses automatic delivery across the profile. After success, Tact sends the next message automatically. Opening the queue pauses delivery for review. Edit, reorder or remove items there. **Send first message** sends only that item. Stopping, failure, relaunch or a change of connection or permissions can leave items paused. Find them in **Activity**. A branch starts without a queue.

- In **New chat**, tap the agent name to switch agents. The model name opens the picker for this identity. New chats use the latest saved agent settings. A draft stays in memory for the selected agent or conversation until it is sent, deleted or the app exits.
- Choose **Add attachment** beside the message field to insert plain text, source, JSON or a PDF with selectable text. Review the draft before sending. The file limit is 4 MiB and extracted text must fit in 64,000 UTF-8 bytes.
- Tap **+** to attach up to three photos or take a picture. Tact converts each image to JPEG and stores the sent copy with this profile. The selected model receives images for that turn. Later turns use text history. Retrying a photo message sends the images again.
- **Settings → Voice and dictation** uses Apple’s on-device transcription by default. Choose the system language or a supported locale. Choose the system voice or a voice available on the device. **Read new replies aloud** speaks completed replies in the open private chat. Use **Read aloud** in a message menu for one reply. Starting dictation stops playback. For a saved provider with a compatible audio endpoint, choose a transcription model from the catalog or enter its ID. Stop the recording within three minutes. Review the host and tap **Upload** or discard. Remote transcription returns editable text after upload. It never sends the message automatically.
- In an existing private chat, start Apple dictation with an empty draft and turn on **Voice conversation**. Four seconds of unchanged text triggers sending. The app reads the completed reply and listens again only after playback finishes. Stop playback, discard dictation or leave the chat to end the loop. This mode excludes remote transcription, groups, attachments and YOLO.
- **Add transcription service** accepts a standalone HTTPS endpoint on your LAN or online. Use the full upload URL, a model ID and an optional bearer key. Saving a new service selects it. The endpoint must accept multipart `model` and `file` fields with M4A audio and return a JSON `text` string. Re-enter the key when editing. Swipe to delete a service. Removing the active service returns to Apple dictation. Keys stay in the profile’s Keychain. A LAN upload still leaves your phone. Choose **On this device** to keep recognition local.
- Tap the microphone to dictate. Watch the microphone level and text in the composer. Stop to edit, or discard to restore your draft. Group messages always require a tap to send. On-device transcription may need speech assets for your language. In direct chats with an empty draft and YOLO off, you can opt in for one recording to send after four seconds of unchanged text. Stop or cancel before the countdown ends to prevent sending. A revised final transcript stays available for review.
- Use `/access` to open this identity’s tool permissions. Type `/` for the complete command list. Type `@` and choose a bot to open a private draft. This leaves the message unsent. Group mentions address members within the discussion.
- Tap the context indicator to see the last reported request and model limit. Choose **Context display** there or long-press the indicator for **Gauge**, **Percentage** or **Tokens**. This preference applies to private chats in the current profile. Gauge and Percentage show a chart icon when the limit is unknown. Tokens only needs a reported count. Without usage data, the chart icon remains. Opening the model settings or context sheet refreshes the selected model from the provider when idle. Missing limits stay unknown. Reasoning options require explicit levels in the catalog and a compatible endpoint. **Compact now** asks the selected model to summarize earlier completed text. Enable **Compact automatically** to choose a threshold from 50% to 95% of the reported limit. The initial setting is 80%. Summarizing uses an extra request. Tact keeps the newest exchange and retains the full transcript. **Use full history** drops the summary.
- Tap the statistics below a finished reply to open **Message details** and see elapsed time and reported input, output, cached and reasoning tokens. Usage sums reported model calls, including delegated work. A missing report leaves counts incomplete. These figures are unsuitable for billing.
- Open a prompt’s menu and choose **Edit in new chat** or **Try again in new chat**. The new conversation copies earlier turns. The original remains in History.
- Open **History** at the top left of Chat. Search by agent name, prompt or answer. Open **Activity** to revisit a run. A stopped or failed answer stays visible and is skipped when preparing future context.
- Scroll up to read an earlier answer. Use **Jump to latest** to return to the end. Open an HTTPS reply link in the speaker’s browser. Copy a complete reply using the button beside the agent’s name.
- Replies can include headings, numbered or bulleted lists, task checkboxes, quotes and pipe tables. Use at least three dashes per table separator. Tables larger than 12 columns or 100 data rows remain text. Checkboxes display the author’s report and cannot change a task.
- If a compatible provider does not support streaming with tools, turn off **Stream agent responses** in **Provider and model**.
- Tact shows a retry timer for short, temporary failures. Stop cancels a pending wait. If a request may have reached the provider, automatic retries stop. Check [recovery behavior](Recovery.md) before sending it again.
- Choose **Retry** to replace a partial response in the same chat. After a completed tool batch, **Resume** retries just the pending model request. The saved exchange can contain file contents and memory. Use **Discard** to remove the recovery data while keeping the visible transcript.
- Ask for a fenced `chart` block containing a JSON object such as `{"Mon":3,"Tue":5}`. Tact displays up to 24 numeric entries as bars. Other fenced blocks display as copyable text.

## Set tool access

A direct tool turn has a budget of 24 parent actions across at most ten model exchanges. Repeated SSH commands, identical team requests and repeated delegation requests stop the batch before execution. Check the previous result before intentionally repeating an operation in a new turn.

Tap a task notification to open its profile and Activity details. An approval notification opens a decision only when its original action is still pending. The notification itself never approves anything. Choose **Review later** to leave a request pending during the current app session. Return through **Activity → Needs attention**. Quitting interrupts the request. An eligible saved proposal can be reviewed again with **Resume**. No saved decision authorizes a new action. **Approval expired** means a pending request was interrupted. **Outcome unconfirmed** means a remote action may have run. Check its destination before retrying. The activity details include the action ID.

**Delegate workspace research** lets a private assistant request up to three file or folder reads. It receives the assignment separately from the parent history. Each read follows the parent’s permissions. It cannot read the root memory file, write files, call remote tools or delegate again. Ordinary parallel delegation remains tool-free. A turn uses one delegation mode. After a research result, recovery checkpoints stay off for that turn to avoid replaying previously authorized file contents.

**Read visible page text** requires browser access, an exact HTTPS page opened in this chat and separate approval on each read. Up to 12,000 characters may reach the model, including private account data. Only approve a page you have checked. A site may update its content between approval and capture.

During streamed tool calls, **Preparing tools** shows the number of requests taking shape. Execution waits for the complete validated batch. Rediscovering a plugin compares current definitions with previously granted tools. Inspect changed schemas and select the tools again before saving.

In automatic mode, choose **Always ask** for tools requiring individual approval. Restrictions from the original conversation remain in effect. Requiring approval for memory access also covers the corresponding file tool. Use the browser button above the composer to inspect an active page.

Create an agent under **Agents**. Tap its name to start a conversation. Tap the info button to open its profile. You can also tap the title in Chat to search agents by name or role and open a profile from the results. The role is a short label. Put behavior and constraints in **Instructions**.

Tap the profile header to edit its name, role, icon and color. Choose **Model**, **Tool access** or **Plugins** for the corresponding settings. **Chats and usage** limits history and reported counts to this identity. Channels have a separate history. The compass in **Files, memory and browser** opens that identity’s browser. The same mark identifies the agent in group discussions and bot connections. You can turn individual tools off. A conversation keeps the original instructions. Tightening access also restricts existing chats. Open a new chat for newly granted tools.

**Table 1. Choose the authority for a direct conversation.**

| Setting | Effect |
| --- | --- |
| Chat only | Streams text without tools. |
| Ask each time | Displays each operation and its arguments. Denial returns a refusal to the model. Enter a reason to include feedback and hide the approval button. |
| YOLO | Allows the registered tools automatically, including file replacement, memory updates and additional model calls. |

Agents can list, read and replace text files in their own folder. Each write accepts up to 64 KiB. Memory occupies `memory.md`. Tool results go to the selected provider. Delegation permits one batch of up to three independent requests per turn. Ordinary children have no tools. Workspace research runs up to three assignments in sequence, each with up to three scoped reads and separate results.

Expand the action count above a reply to see what ran. Permission and outcome are recorded separately. A failed write can be allowed. **Memory updated** appears only after the file write succeeds. Each delegated assignment has a separate outcome. If one assignment fails, the parent receives the other results in assignment order along with a short failure message. Tact stores up to 100 characters of each assignment in the conversation. Older entries retain their original event text.

Choose **+ → Plugins** next to the message field. Open **Connections → Tool access** to change permissions. **Browse** loads compatible third-party listings immediately. Search filters active listings in the [MCP Registry](https://modelcontextprotocol.io/registry/about). Review the publisher and HTTPS address before contacting a server. Use **Sign in with browser** for same-origin servers offering public OAuth client registration and S256 PKCE. Tact requests an ephemeral browser session. When supported, Tact renews expiring credentials before a request. If renewal fails, sign in again. Tact does not replay a failed tool call. You can also use **+** to enter an HTTPS MCP endpoint and an optional bearer token. Tap **Discover tools**, inspect the tools, select up to twelve and tap **Install**. Installation saves an identity-specific connection. No executable code is downloaded. Start a new conversation to grant access. Tool descriptions reach the model, and approved arguments reach the server. YOLO can run enabled plugin tools without review. Built-in actions marked for mandatory review still ask first. Check a server directly after an unconfirmed action before retrying.

Export an identity’s workspace as a ZIP of up to 32 MiB. Memory is opt-in. Hidden entries, symbolic links and OS images are excluded. Review files before sharing.

Open **Library → Workspaces** to browse bots and agents by name. The **Workspace** section of each profile opens the same folder and shows its total size, including memory and image archives. Chats, attachments and browser data are stored separately. The browser button in a workspace uses that identity’s web data store. A bot profile also lists its groups and whether it leads each one. Tap a group to open the discussion.

Open **Reply usage** in an agent or bot profile for daily and per-model totals over seven days, thirty days or all retained history. Completed replies without a usage report are counted separately. This view excludes copied turns and standalone compaction calls.

## Chat with a bot

In **Bots**, tap **+**. Choose a name and instructions or start from an existing agent. The copy has its own ID, tool controls, browser data, memory and files. It does not inherit the original agent’s access. A bot can select a saved provider and model independently of its source agent. Select **Create** to open the first chat. Tact runs the conversation loop on iOS and sends requests to the selected provider. A messaging account and desktop are unnecessary.

- Search the inbox by bot name, group name or message. Under **Messages**, choose a result to open the matching private chat or group at that message.
- Tap a bot to return to its most recent chat or an unsent new draft. Tap **New chat** for a separate thread with the same bot. Tools can access the bot’s memory across threads when permitted.
- Select **Chat history** to find, open or delete a thread. Edit or retry a prompt from its menu to create a branch. Private messages stay out of channel delivery.
- Tap the bot name above its private chat to open **Bot settings**. Edit instructions and permissions, manage files and memory or add an optional channel. Start a new chat to apply changed instructions.
- Swipe toward the trailing edge to pin a bot or the leading edge to pause it. Pausing stops a discussion if this bot is one of its selected speakers. Resume from its chat or settings.

## Run a discussion

Open **Shared space** in a group to edit a note, add completed messages or preview Markdown and drawings. Saving makes the note available to the selected bots and their providers on future group requests, including retries. Each bot reply records the revision ID. A group keeps up to 12 revisions of 32 KiB each. Select an older revision and save to restore it. Sharing exports the current draft only. Clearing history removes the notes. This space belongs to the local profile.

Use **Share messages** to select completed messages. Preview the speaker names and text before sharing. Message bodies can contain sensitive material. Private task histories and configuration are excluded.

Agents and bots can return a diagram in a fenced `drawing` block. Choose **Prepare image** and **Share drawing** for an image, or copy the JSON source. Invalid drawings remain readable as code.

Choose **Draft private assignment** on a completed message and select a member. Tact copies the message into a private draft. Edit it and check the recipient and tool access before sending. In the resulting private chat, **Open original message** returns to the source. **Draft reply to group** copies the latest completed reply into the group composer for review. Check its contents and recipients before sending. Tact preserves an existing group draft.

1. In **Bots**, tap the people icon for **New group**. You can also open a bot’s menu and choose **New group with this bot**.
2. Select two to six bots in the order you want them to reply. Use **New bot** to create a missing member. Enter a name or keep the suggestion, then tap **Create**.
3. Write your message. Tap the people button beside the field to pick specific speakers and their order. **Everyone available** skips paused members. You can also start a message with one or more names, such as **@Editor @Planner Review this timeline**. If a name is shared, remove the mention and use the picker.
4. Check the names and reply count above the field. Tap **Send**. Each speaker sees earlier replies in this branch. A single speaker answers once. With multiple speakers, you can choose up to three rounds. Six speakers over three rounds can make 18 provider requests.
5. Swipe toward the trailing edge on a message to reply to its branch. Tap a quote to return to its parent. From a message menu, choose **Regenerate** to ask the same bot again, **Open task** to review a request or **Message details** to inspect identifiers and the recorded model.

Choose **Send to group** from a completed message’s menu. The destination’s **Group inbox** lets you accept or decline it. Accepting copies just that message into a separate discussion branch. Reply to the accepted message to ask the optional group leader, or change recipients. Send a completed answer back using the same menu. No model runs automatically on arrival. In a private chat, a leader with explicit team permissions can list group and bot IDs, preview incoming messages, accept or decline deliveries, forward its own completed group replies and invite existing bots. Invitations share prior group history. Each permission starts off. Start a fresh chat after granting access.

Choose **Plugins → Connections → GitHub** and enter the repository as owner/name. Public reads need no token. For private access, provide a fine-grained token limited to that repository. The connection lasts for the app session. Enable **Read GitHub repository** for the identity and open a new private chat to share branch, commit, issue, pull request, release or workflow summaries with the model. Each lookup returns up to 20 entries. Open a workflow run for its commit, jobs and artifact metadata. Select a job for annotations and use **Open on GitHub** for the full run. Grant **Read workflow diagnostics** separately to share job summaries and up to five annotations from each of the first three failed jobs with a private chat. Annotations may contain private source details. To create an issue or a draft pull request, enable publishing when connecting, supply a repository-scoped token with the corresponding write permission, then grant the specific tool. Pull requests require two existing branches in the same repository. Each publication needs approval. If confirmation is lost, inspect GitHub before retrying. Commits and pushes still require a separate tool or host.

Open **SSH console** from an agent or bot profile. Enter the host, port, account password and OpenSSH host public key obtained independently from your administrator. For a private server, enable **Use SSH jump host** and enter the gateway account and its own public key. Tact carries the destination SSH session over a direct TCP channel and verifies both keys. Each command opens a new SSH session and checks the server key. Use **Forget login** to remove the in-memory credentials. Remote processes may survive disconnection.

In **SSH console → Terminals**, enter a name and tap **New terminal**. Open several independent shells and switch between them in the console or **Activity**. Each keeps its working directory, draft, column width and up to 64 KiB of output while connected. Use **Interrupt** for Control-C. Input is visible. Avoid secrets and full-screen programs. Chat tools use separate one-command connections.

For persistence across network loss or app relaunch, install [dtach](https://manpages.debian.org/unstable/dtach/dtach.1.en.html) on your Unix host and turn on **Keep running on server** before creating a terminal. **Detach** closes the SSH connection. Sign back into the same host account under the original profile and identity and tap **Find server sessions** to reattach. Press Return if the prompt is blank. Type `exit` in the remote shell to end it. The host must keep user processes alive after logout. Server restarts can end sessions. Detached output and local drafts are not replayed.

Forgetting or replacing a login closes its local terminals. Ordinary shells cannot be restored after disconnection. Persistent sockets live under `~/.tact-shells/<profile>/<identity>` on the server. Anyone with the same remote account can access them. Use separate server accounts for security isolation.

From a host session choose **Docker containers → Find running containers** to inspect names, images and network membership. Choose a target to replace the connection for this identity. Existing chats lose SSH access. The isolation check runs again before each command.

For an existing Linux container, choose **Run inside Docker**, enter its full 64-character ID and use a POSIX shell account on the SSH server. The default **Require network mode none** checks Docker’s reported network mode before execution. Exit 125 can indicate the check failed. The check neither reconfigures the container nor guarantees host isolation. Use a trusted host and a dedicated, unprivileged container without host sockets or sensitive mounts.

To enable a private chat, grant **Run SSH commands** and start a new conversation. After reconnecting SSH or GitHub, start a new chat. Existing chats cannot inherit replacement connections, even for the same host or repository. Use a restricted server account. Commands can access everything available to that account. Review output for sensitive data before granting access. The model receives up to 64 KiB of output. The client closes the transport after 60 seconds. Git and gh must be installed and configured on the host.

**Workspace tools** start disabled. You can create folders in Library or in an identity’s workspace. Explicit folder grants enable creating folders and listing their contents in a private chat. Tool paths support up to eight components. Read and write grants cover files inside existing folders. Storage and usage includes subfolders, memory and system image totals.

Browser access starts disabled. Allow a single HTTPS origin in Tool access, then start a new private chat. The browser tool opens a page in the identity’s store and reports its title. Open **Activity → Browser** to watch. Back leaves the page open while Tact runs. Close the page to stop loading. The origin check applies to navigation. Embedded resources may contact other hosts.

To download an image, add a direct HTTPS source with its SHA-256 checksum in Operating systems. Grant listing and download separately. Each verified file appears in the identity’s folder under its digest with an .img extension. This step stores the file only. For a registry, open the repository in Settings and choose **Save registry source**. Grant version lookup and archive download separately. Choose an exact tag. Activity shows download stages and the archive appears under the requesting identity. JSON catalogs stay in Settings.

**Settings → Transfer settings** exports a JSON file with image sources, voice and cache settings. Inspect source URLs before sharing. Importing adds sources without replacing existing addresses. **Operating systems → Import system image** checks the complete file against a SHA-256 value you provide before saving it. The file checksum differs from an OCI manifest digest. Use Share in Library to export the archive. The importer does not unpack or boot it.

**Plan · read only** limits tools to approved reads of files and memory. In **Ask each time** or **YOLO**, enabling **Create bot** allows the identity to create a separate chat-only bot. The new bot inherits no tool grants. Reading browser text, publishing to GitHub and launching hosted workflows always require review, including in YOLO. A tray marks pending deliveries in Bots. Open **Delivery details** in the group inbox or **Message details** on the original message to see both group IDs, the delivery ID, timestamps and reviewer. These local IDs identify records and do not verify a digital signature. Clearing history clears deliveries.

**Group privacy.** Selecting speakers controls who replies. All group members share the discussion. Use a private bot chat for confidential messages. [Shared tools and peer review](SkillsAndTeams.md) are optional. Group speakers have no access to private tool results, files or memory unless you include them in a message.

Tap the group title to rename it or change membership. Adding a member to an existing discussion asks for confirmation because its model may receive earlier messages. Use the group’s menu to pin it.

## Manage connections

Plugin listings can load small raster icons from GitHub’s raw content and avatar hosts. Other sources use a system symbol. Check the publisher and endpoint before granting access.

Open a bot and choose **Bot settings → Plugins → Connections → Channels**. Channel transcripts are separate from private chats and appear in **Channel history**. A channel shares its owner’s files, memory and tool permissions. Review them before connecting. Use a dedicated account for a foreground listener. Configure the allowed sender and optional group. In a group use a leading mention of an active account name, a reply to the connected account, or the command shown in settings. Replies can be visible to the whole group. The listener reuses a thread for the same identity, account, sender, chat, topic and provider endpoint within a profile. A busy profile queues the current message in memory. Listening continues across tabs and profile switches while Tact is active. Disconnect in Channels or pause the bot to stop it. iOS can suspend the listener in the background. Tokens stay in memory only. The listener sends long replies in up to eight parts. A longer reply stays in the transcript for manual copying. If delivery is unconfirmed, check the recipient’s chat before resending. Only fully sent replies return to the model as conversation history. An active connection can edit or remove a single-part reply, react to the source message or send a reply as a text file. Confirm the destination first. The original local transcript remains. Opt-in document reading accepts captioned UTF-8 text up to 64 KB. The listener skips an unsupported document and its caption together. Activity shows delivery status separately from generation. A connection may consume updates intended for other clients.

See [group routing](../App/Core/Groups/GroupRun.swift) and [tool execution](../App/Core/Tools/AgentRun.swift) for the implementation.


### Import an offline speech model

Apple dictation remains the default. Under **Voice and dictation → Local models**, import a trusted standalone Core ML `.mlmodel` file up to 512 MiB. Select the imported model, record, stop, review the text and send manually. Swipe to delete. Selecting **On this device** restores Apple dictation.

The model must accept one Float32 `audio` tensor shaped [1, N] with 16,000–480,000 mono samples at 16 kHz. It must output Int32 `tokens` shaped [1, T] or Float32 `logits` shaped [1, T, vocabulary size]. The decoder accepts up to 8,192 frames and two million scores per window. It chooses the highest score at each frame. Supply the JSON string array `ctc_vocabulary` in creator-defined metadata with an empty blank at index zero. Include literal spaces in tokens where needed. Tact pads the final window with zeros. Models that need a separate tokenizer, decoder or feature extractor require another adapter.

## Schedule a private message

Open an agent or bot profile and choose **Scheduled messages**. Confirm the provider and model before scheduling. Choose once, hourly, daily or weekly. Each delivery starts a fresh chat. [Skills and workspace reads](SkillsAndTeams.md) are opt-in. By default, keep that profile active in the foreground with Settings closed. Messages expire after five minutes. Enable **Allow background refresh** on individual schedules to allow delivery within one hour, including from inactive profiles. iOS chooses the wake time. Protected files and credentials require an unlocked device. A missed window expires without replay. An interrupted request can appear in Activity. Check its status before retrying. A changed model, address or instruction set blocks delivery. Review the saved configuration before rescheduling. Tact stores the prompt in the profile until delivery or removal.

## Review tools and activity

- Open **Run limits** in each agent or bot profile to cap parent model rounds and child assignments. The optional write limit checks workspace size before a file or memory tool writes. Manual imports, remote writes and image downloads are outside this limit.
- Use **Plugins → Installed → Check plugin compatibility** to contact enabled servers and compare saved definitions. Open a changed server, rediscover and review tools before saving.
- Save one page per identity from its Activity toolbar. Only URLs without a query or fragment are eligible. Reopening loads the URL anew in its original conversation after rechecking permissions. Form contents are not saved.
- **Fill search field** always requires approval. A page can observe text immediately. Tact only fills one empty visible search input and leaves submission to you.
- Under **Notifications**, enable **Live Activities** for the main private chat. The Lock Screen shows status and elapsed time. In Shortcuts, choose **Open workspace files** or **Start private request**. Shortcuts resolve identities only in the active profile. Sending requires confirmation and starts a tool-free conversation.
- Inspect child assignments from a turn in Activity. Research assignments link to their individual reads. Older receipts may lack these links.
- **Remote runs** retains status changes observed while this profile is active and connected. Reconnect the same repository and identity after relaunch. A completion follow-up queues one tool-free message with the run number and outcome. The normal five-minute foreground delivery window applies. Removing a watch leaves the remote workflow running.
- In **GitHub → Stage changes**, fetch the branch, add workspace files by relative path, inspect each copy and confirm the commit. Tact creates regular files through the [Git database API](https://docs.github.com/en/rest/git) and requests a non-forced update. Local staging is temporary. Confirm the branch state on GitHub if the response is lost.

Activity separates recoverable private replies from recent history. Open the reply and review the checkpoint before retrying. Actions with an uncertain outcome require checking the destination first.

Use **Open activity** in Shortcuts or tap the widget heading. Neither action grants permissions. In plugin discovery, search names and descriptions, filter selected tools and inspect input schemas before saving. Enable **Scroll webpage** alongside **Open website** for a private identity to request one approved scroll at the exact open URL. Reading text still requires separate approval.

Use **Compare commits** in the repository connection for a file list and available patches between two full commit IDs. The corresponding assistant tool returns at most 50 file names and counts. To merge a pull request, enable **Allow reviewed pull request merges**, grant **Merge pull request** and start a new chat. Review the destination on GitHub before approval. GitHub verifies the head SHA. The base branch can still change. If the result is uncertain, inspect the pull request before another attempt.

GitHub file tools can read UTF-8 files up to 24,000 bytes. To replace a file, enable updates on the connection and grant the identity the update tool. Review the branch, path, replacement and original blob SHA before approving. A conflicting edit requires a new read.

For GitHub, enable **Allow branch creation** when connecting and grant **Create Git branch** to the identity. Start a new chat. Confirm the repository, new branch and full commit SHA before creation. A branch can trigger repository workflows. The tool cannot overwrite a branch. Check the repository before repeating an unconfirmed write.

## Notifications and widgets

Under **Settings → Notifications**, choose approvals, completed tasks, failures, scheduled reminders or group inbox alerts for this profile. Sound, foreground banners and profile name visibility are separate choices. Reminders and group inbox alerts start off. A scheduled reminder opens the original profile. It does not run a model while Tact is closed. Resolving an approval clears its alert.

The medium Home Screen widget shows the last recorded task, approval, queue, schedule, inbox and terminal counts. Small and rectangular widgets show a compact status. Tap **Tact** to open Activity. Widget data contains counts and the update time, without messages, server addresses or keys. Both signed targets must share the App Group. iOS controls refresh timing.

### Mistral

Select Mistral and use **Verify** with your API key. Tact reads [model capabilities](https://docs.mistral.ai/api/endpoint/models) from the live catalog. Context length, image input, function calling and chat support stay unknown when omitted.

### Groq

Use the Groq preset with an API key. Tact requests the [live catalog](https://console.groq.com/docs/models), ignores explicitly inactive entries and keeps missing capabilities unknown. Check the selected model supports [chat completions](https://console.groq.com/docs/openai) before sending.

## Activity and monitoring

The chart button opens profile-wide usage. **Tokens** groups completed replies by model and day. **Limits** opens per-identity budgets and the optional OpenRouter key report. The provider check runs when requested. Unknown usage stays unknown.

A due prompt can use a parallel reply slot when a different identity is busy. Workspace reads are off by default. Enabling background refresh also permits delivery while a different profile is open. iOS controls when background refresh runs.

In Activity, choose a saved page and **Watch page title**. Tact checks about every 15 minutes while the profile is active, using that identity’s WebKit store. The page can run scripts. No page text goes to the model. An open session takes precedence. Stop checking before changing site access. See [Host jobs](HostJobs.md) for independent hourly public-page checks.

In the SSH console, choose **Remote scripts** and detect runtimes. Tact offers Python 3 and Node.js only when found on the selected host or container. Review the destination before running. The script shares the remote account’s privileges. It may appear in server logs.
