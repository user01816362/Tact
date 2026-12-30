---
title: "Tact"
date: 2026-12-26
last_updated: 2026-12-31
version: 1.0.0
status: development
audience: [users]
---

# Tact

> **BLUF:** Tact is a native iPhone and iPad app for model chat, local agent tools, private bot chats and group discussions. The app targets iOS and iPadOS 27. Durable host execution and operating-system runtime support remain in development. Nightlies are unsigned development builds. Bring a provider API key and a signing tool.

**Contents**

- [Install a nightly](#install-a-nightly)
- [Start a conversation](#start-a-conversation)
- [Find a guide](#find-a-guide)

## Install a nightly

1. Open the [nightly release](https://github.com/user01816362/Tact/releases/tag/nightly). Download both `Tact.ipa` and `Tact.ipa.sha256`.
2. In the download directory, run `shasum -a 256 -c Tact.ipa.sha256` before signing. If verification fails, discard the download.
3. Sign and install the IPA. Keep the widget extension and grant the same App Group to both targets for shared activity summaries.

## Start a conversation

Tap **Choose model** above the message field in Chat. Select a preset or enter a compatible HTTPS endpoint, API key and model ID, then tap **Save**. Send a short message. Open a prompt’s menu to edit or regenerate it in a separate conversation.

Tact sends the current agent instructions and completed conversation turns to the selected endpoint. Review the destination before sending an existing conversation to another provider.

## Find a guide

**Table 1. Choose a guide by task.**

| Task | Guide |
| --- | --- |
| Start a group, reply to a particular bot or understand a tool request | [Conversations and agents](Docs/Conversations.md) |
| Switch accounts, clear cache or remove saved data | [Profiles and storage](Docs/Storage.md) |
| Run a scheduled prompt on a Mac | [Host jobs](Docs/HostJobs.md) |
| Add a system image catalog or verify a download | [System images](Docs/Images.md) |
| Edit Swift files and test Studio | [Swift files and Tact Studio](Docs/Compiler.md) |
| Follow a task through the app | [Architecture](Docs/Architecture.md) |
| Understand navigation, chat layout and iOS 27 UI choices | [Interface design](Docs/Interface.md) |
| Review the target UX, runtime boundary and 1.0 implementation gates | [Product plan](Docs/ProductPlan.md) |
| Build and publish through GitHub Actions | [Release operations](Docs/Releases.md) |
| Check outstanding release requirements | [Delivery plan](plan.md) |
| Change the source | [Contributor instructions](AGENTS.md) |
