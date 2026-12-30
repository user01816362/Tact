---
title: "Profiles and storage"
date: 2026-12-26
last_updated: 2026-12-31
version: 1.0.0
status: development
audience: [users]
---

# Profiles and storage

> **BLUF:** A profile owns its provider settings, conversations, groups, library and agent workspaces. Profiles separate data inside the same app. Anyone with access to the unlocked app can switch profiles.

**Contents**

- [Switch profiles](#switch-profiles)
- [Choose what to remove](#choose-what-to-remove)
- [Notifications and widget](#notifications-and-widget)
- [References](#references)

## Switch profiles

Open the profile button at the leading edge of any main tab to switch profiles. Choose **Settings → Manage profiles** to create or rename a profile. Personal keeps the original history and credentials from earlier builds. A new profile starts with a separate Keychain namespace.

Switching profiles keeps existing chat tasks in memory while the app can run. Return to the originating profile for a pending approval. iOS can suspend the process. Relaunching marks unfinished replies as interrupted. A remote action already performed may still have consequences.

## Choose what to remove

**Table 1. Data affected by cleanup commands.**

| Action | Removed | Retained |
| --- | --- | --- |
| Clear browser cache | WebKit disk and memory cache for the profile and its agents | Cookies, files, history and keys |
| Clear browser cache on launch | Same cache when Tact starts | Other profiles’ preferences |
| Clear conversation history | Direct and bot chats, group messages and all drafts in this profile | Groups, agent files, memory, keys and library |
| Delete an agent file | The selected file, including memory if chosen | Other files and chat copies |
| Remove a provider | The selected endpoint’s credential and saved model choices for that endpoint | Other endpoints and profiles |
| Delete a Library item | The imported copy or downloaded archive | Original external document and text already sent |

Open **Settings → Storage and usage** to see file sizes and counts for direct requests, bot requests and group replies. Expand an agent to see its counts and open its files. [Usage](../App/Core/Conversations/Usage.swift) counts saved attempts, including failed and stopped ones. Newly copied branch context is excluded. Older archives lack copy markers and can include duplicates.

The **Agents** and **Bots** sections list files, memory and usage separately. The storage totals cover the history archive, chat photos, Library and workspace folders. Browser data and Keychain overhead are excluded. Token counts include reported requests. Tact does not estimate charges.

When this version first opens a profile, it moves existing bot folders to a dedicated Bots directory. It keeps each bot’s original ID and preserves file contents. If conflicting directories exist, Tact leaves them separate and disables changes to protect the archive.

## Notifications and widget

Enable task notifications per profile. A notification can reveal the profile name and task state on the Lock Screen. The widget receives counts, active and waiting flags and an update time. It omits messages and keys. If the widget shows no summary, check that both signed targets share the configured App Group and open Tact again. Widget refreshes are scheduled by the system.[^widget]

## References

[^widget]: [Apple, keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date), accessed 2026-12-26.

## Import workspace files

From an agent or bot profile choose **Import folder or Tact ZIP**. Review the selected source before granting access. Tact copies up to 512 files and 32 MiB into a new folder. The import accepts Tact’s original stored ZIP format and checks the archive before writing. Files named memory.md inside the new folder are ordinary files readable by file tools. They do not replace active memory. No chats, keys, browser state or settings are restored. An imported folder is a copy with no ongoing access to its source.

## Restore a local profile

Choose **Profile backups** in the transfer screen. Close active sessions and finish drafts before creating a backup. Copies include the saved profile archive, identity folders, attachments, Library files and imported speech models. They remain on this device. Deleting the app can remove them.

Restoring creates a safety copy first and switches to a separate directory. Review tool access, bot pause states, schedules and account connections before use. Pending follow-ups are discarded to avoid sending them twice. The profile name, Git histories, installed guest images and local snapshots are included. Keychain credentials and browser state remain current. Saved page watches stop. Independent host jobs continue on their Mac. Previous working directories remain on disk after a restore. Allow extra storage for both the safety copy and restored files.

## Offline Git

Open an agent or bot profile and select **Offline Git**. Stage regular workspace files by relative path, enter a message and commit. The index accepts 4 MiB of staged files, each up to 1 MiB. Stored Git objects are limited to 16 MiB per identity. Commits use the local author Tact and the address local@tact.invalid.

Choose **Check out to a new workspace folder** to copy the committed files for this identity. The checkout respects the workspace write budget. Open **Tracked files** to read, edit or stage deletion of a tracked file. Branch operations affect the Git store. They leave workspace files alone. Commit or unstage changes before switching branches. Merge combines independent edits. Rebase replays linear history. A conflicting file stops the operation without changing the current branch.

For an empty store, enter an HTTPS clone URL ending in .git, an existing branch and an optional access token. Fetch records the tip under a remote_ branch. Merge it into the checked-out branch after review. Push sends reachable commits only when the destination matches the last fetched tip and the update is a fast-forward. Check remote status before retrying a failed push. Credentials remain in memory.

Transfers target small SHA-1 repositories using [Git smart HTTP](https://git-scm.com/docs/gitprotocol-http). The reader accepts version 2 packs with regular files, simple path components, at most eight directory levels and reference deltas. It rejects unsupported modes, symlinks, submodules and oversized histories. The limits are 8,192 objects, 20 MiB transferred and 16 MiB decoded. Tags, branch creation on the remote and force pushes are outside this flow.

**Export Git bundle** includes all local and tracking branches. Check the history for secrets. Clone the exported bundle with Git to inspect it on a computer.
