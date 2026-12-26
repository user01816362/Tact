---
title: "Tact"
date: 2026-12-26
last_updated: 2026-12-26
version: 0.1.0
status: development
---

# Tact

> **BLUF** Tact is a native iOS 27 chat app. The first build still needs GitHub Actions verification.

## Install a build

Download Tact.ipa and its SHA-256 file from a successful Actions run or release. Verify the checksum and sign the IPA with your sideloading tool before installing. Scheduled and manual main builds produce prereleases. Push a version tag such as `v0.1.0` for a stable release.

## Start a conversation

Open Settings from Chat. Enter a model your account supports and an API key. For a custom provider use its full HTTPS Chat Completions URL. Streaming must return text deltas and a final DONE event. Sending includes the agent instructions and completed turns from the current chat, even when you change providers.

Tap an agent to start a conversation. Swipe its row to edit instructions for future chats. Open Activity to revisit a conversation. Swipe a history row to delete it.

Library imports local copies and opens HTTPS pages. Files and web pages stay outside chat context. Chat history is stored on the device. Clear the key in Settings and save to remove it for the displayed endpoint.

See [development rules](AGENTS.md) and the [implementation plan](plan.md).
