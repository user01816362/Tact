---
title: "Profiles and storage"
date: 2026-12-26
last_updated: 2026-12-27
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
| Clear the API key and save | The selected endpoint’s credential in this profile | Other endpoints and profiles |
| Delete a Library item | The imported copy or downloaded archive | Original external document and text already sent |

Open **Settings → Storage and usage** to see file sizes and counts for direct requests, bot requests and group replies. Expand an agent to see its counts and open its files. [Usage](../App/Core/Conversations/Usage.swift) counts saved attempts, including failed and stopped ones. Newly copied branch context is excluded. Older archives lack copy markers and can include duplicates.

File sizes cover the history archive, Library and agent folders. Browser data and Keychain overhead are excluded. Provider tokens and charges are unavailable.

## Notifications and widget

Enable task notifications per profile. A notification can reveal the profile name and task state on the Lock Screen. The widget receives counts, active and waiting flags and an update time. It omits messages and keys. If the widget shows no summary, check that both signed targets share the configured App Group and open Tact again. Widget refreshes are scheduled by the system.[^widget]

## References

[^widget]: [Apple, keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date), accessed 2026-12-26.
