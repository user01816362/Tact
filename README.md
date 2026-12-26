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

## Optional downloads

Open Library → System images for Alpine’s current ARM64 mini root filesystem. The app checks its size and SHA-256 against Alpine’s official catalog. The archive is for export. Tact does not yet execute Linux.

The separate Tact iOS compiler workflow builds Swift, Clang and LLD for ARM64 iOS from the latest upstream Swift release. Select the XCFramework and Studio options for additional outputs. Studio bundles the compiler and its libraries. There is no compiler editor or build command in the app yet. The compiler scripts are adapted from [LiveContainer](https://github.com/user01816362/LiveContainer/blob/cf50daa901db6fa91392420026a00f33e65c31cb/.github/workflows/build-toolchain.yml) under [AGPL-3.0](Tools/Compiler/LICENSE).

## Tool permissions

Use the agent options menu to edit tool access. Start a new chat after editing. Each chat keeps its original instructions and tool grants. Ask prompts for each call. Delegation runs up to three independent model calls once per turn, using only the assignments and no tools. YOLO automatically allows delegation and reading and overwriting that agent’s text files and memory across its chats. The provider receives tool results. Browser cookies and Library imports are outside this tool set. Use a Chat Completions model supporting function calls. Tool runs use nonstreaming responses for up to ten rounds.

## Start a conversation

Open Settings from Chat. Enter a model your account supports and an API key. For a custom provider use its full HTTPS Chat Completions URL. Streaming must return text deltas and a final DONE event. Sending includes the agent instructions and completed turns from the current chat, even when you change providers.

Tap the agent name to start a chat. Use its options menu for files, browser and Telegram. Hold a prompt to edit or retry in a new branch. The paperclip inserts extracted text into the draft for review. Open Activity to revisit a conversation. Swipe a history row to delete it.

Library imports local copies and opens HTTPS pages. Files and web pages stay outside chat context. Chat history is stored on the device. Clear the key in Settings and save to remove it for the displayed endpoint.

See [development rules](AGENTS.md) and the [implementation plan](plan.md).

## Telegram

Open Agents and choose Workspace and Telegram from the agent menu. Enter a dedicated Bot API token and the numeric sender ID. For groups also enter the negative group ID and send `/tact your message` from the authorized account. Replies are visible to the entire group. Start listening and send a new message. Each message starts a fresh conversation using that profile. The token stays in view state. The listener consumes updates for the entire bot, so avoid sharing it with another service. Replies are limited to the first 4,000 characters. Delivery can fail or repeat during interruptions. This foreground feature has no persistent server.

## Profiles and storage

Use the profile button in Chat, then open the named profile in Settings. Personal retains the original local history and provider credentials. Each additional profile has its own settings, chats, agent files, browser stores, library and Keychain namespace. Switching leaves active chat requests running while iOS allows execution. Telegram polling stops when you leave its screen. Open the originating profile to answer a pending tool request. Task notifications are optional. Clearing browser caches preserves cookies, agent memory and downloaded files. Clearing history removes both bot and regular chats in that profile.

## Custom system sources

Choose Library → System images → Add source. Direct files require an HTTPS URL and a SHA-256 digest. JSON catalogs use the following shape, with the actual digest in place of the placeholder.

```json
[{"name":"My image","url":"https://example.org/image.tar.gz","sha256":"64 hexadecimal digits"}]
```

Pull to refresh the catalog and select a file to download. Tact checks the bytes against the supplied digest. A catalog controls its own digests, so choose a trusted publisher. Files remain archives until exported.
