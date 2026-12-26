---
title: "Tact delivery plan"
date: 2026-12-26
last_updated: 2026-12-26
version: 0.1.0
status: proposed
---

# Tact delivery plan

> **BLUF** Establish a working sideloaded chat client before adding autonomous actions. Each milestone requires a successful Actions build and the checks below.

## Delivery order

1. Verify streaming, cancellation, bad credentials, interrupted history, agent edits, file preview and browser navigation on a signed build. Inspect light and dark appearances, large text and right-to-left layouts. Add app artwork before stable release.
2. Add provider-specific adapters and documented OAuth flows where third-party clients qualify. Confirm the destination before sharing existing history across providers. Add attachment previews and explicit send selection.
3. Add live dictation with editable partial text. Make automatic sending opt-in with a cancel countdown. Check denied microphone access and interrupted audio on a physical device.
4. Introduce a typed action registry shared by UI, agent and App Intents. Bind approvals to exact arguments. Start with scoped file reads, reversible edits and read-only IPA metadata. Show changes before committing. Keep guest execution outside the app.
5. Pair a user-owned host for persistent runs, terminals, isolated browser sessions, OS environments and builds. Resume events by run ID and sequence. Verify reconnects never repeat a write. Bound child runs by tools and budget. Return generated projects and plugin manifests for review.
6. Deploy agent profiles as Telegram bots with per-channel grants, group threads, schedules and editable isolated memory. Verify revocation and duplicate-event handling. Add widget summaries, Live Activities and notifications when the signing profile supports them. Keep Activity authoritative.

## Evidence

Use the [research synthesis](/Users/user/ios-agent-workspace/ResearchReport.md) and its linked reports for platform constraints. Follow [Apple’s speech sample](https://developer.apple.com/documentation/speech/recognizing-speech-in-live-audio) for device checks.
