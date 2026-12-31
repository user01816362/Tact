---
title: "Tact identity"
date: 2027-01-01
last_updated: 2027-01-01
version: 1.0.0
status: development
audience: [design, engineering]
---

# Tact identity

Use [TactBrand](../App/Design/TactBrand.swift) for the first chat and disconnected provider state. The mark follows the split crossbar and angled stem of the [launcher icon](../App/Assets.xcassets/AppIcon.appiconset/Tact.png). Keep it upright in either writing direction. The wordmark uses the system title style in bold. The whole lockup has a single accessible name.

| Element | Use |
| --- | --- |
| Mark | Blue in light appearance and periwinkle in dark appearance. Reserve one mark per welcome surface. |
| Controls | System foreground, tint, text styles and Liquid Glass. Keep brand color off permission and status controls. |
| Identity | Use [AgentMark](../App/Design/AgentMark.swift) with the saved accent and symbol or initials. Keep the identity name alongside its mark. |
| Activity | Pair state color with a distinct symbol and a localized label. Use the computer symbol for host snapshots. |
| VoiceOver | Hide decorative paths and preview shapes. Read the editable name, model and permission level independently. |

## First conversation

Open an empty profile. Choose Get started, connect through the existing provider screen, and select a model. Confirm the profile name and review tool permissions. When several agents exist, select one as the default. Try a draft inserts an editable prompt. Existing drafts take precedence. Skip dismisses guidance without sending data or requesting device permissions.

## Review on a signed phone

Check the wordmark at accessibility text sizes in both appearances. Repeat with Arabic. Verify that the logo remains upright, buttons remain reachable with the keyboard visible and Skip never discards the composer draft.
