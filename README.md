---
title: "Tact"
date: 2026-12-26
last_updated: 2026-12-26
version: 1.0.0
status: development
---

# Tact

> **BLUF** Tact is a native iOS 27 chat app. The first build still needs GitHub Actions verification.

## Install a build

Download Tact.ipa and its SHA-256 file from a successful Actions run or release. Verify the checksum and sign the IPA with your sideloading tool before installing. Main pushes, scheduled and manual main builds produce prereleases. Push a version tag such as `v1.0.0` for a stable release.

## Linux toolchains

Run the Linux workspace toolchain workflow with Alpine or Debian and the desired language options. Download the archive and matching checksum for your Linux host architecture from the tools prerelease. Verify with `sha256sum -c arm64.sha256` and load with `docker load -i arm64.tar.gz` on ARM64. Substitute amd64 on Intel hosts. The images require a Docker host.

## Tool permissions

Swipe an agent to edit tool access. Start a new chat after editing. Each chat keeps its original instructions and tool grants. Ask prompts for each call. YOLO allows reading and overwriting that agent’s text files and memory across its chats. The provider receives tool results. Browser cookies and Library imports are outside this tool set. Use a Chat Completions model supporting function calls. Tool runs use nonstreaming responses for up to ten rounds.

## Start a conversation

Open Settings from Chat. Enter a model your account supports and an API key. For a custom provider use its full HTTPS Chat Completions URL. Streaming must return text deltas and a final DONE event. Sending includes the agent instructions and completed turns from the current chat, even when you change providers.

Tap Chat under an agent to start a conversation. Tap the name to browse its private files and website profile. Swipe its row to edit instructions for future chats. Open Activity to revisit a conversation. Swipe a history row to delete it.

Library imports local copies and opens HTTPS pages. Files and web pages stay outside chat context. Chat history is stored on the device. Clear the key in Settings and save to remove it for the displayed endpoint.

See [development rules](AGENTS.md) and the [implementation plan](plan.md).

## Telegram

Open Agents, select a profile and open Telegram bot. Enter a dedicated Bot API token and the numeric private chat ID. Start listening and send a new message. Each message starts a fresh conversation using that profile. The token stays in view state. The listener consumes updates for the entire bot, so avoid sharing it with another service. Replies are limited to the first 4,000 characters. Delivery can fail or repeat during interruptions. This foreground feature has no persistent server.
