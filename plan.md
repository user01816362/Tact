---
title: "Tact release criteria"
date: 2026-12-26
last_updated: 2026-12-26
version: 1.0.0
status: development
audience: [engineering]
---

# Tact release criteria

> **BLUF:** Target version 1.0.0 remains in development. The native client is in place; durable host execution, bot deployment, live voice, and several release requirements are still outstanding. Use nightlies for integration. Record the commit, device, signing configuration and observed result for each release check.

**Contents**

- [Verify the current app](#verify-the-current-app)
- [Complete the remaining systems](#complete-the-remaining-systems)
- [Product plan](#product-plan)
- [Release evidence](#release-evidence)

## Verify the current app

- Sign a nightly, retain its widget and verify the shared App Group. Repeat without shared access and confirm the app still opens.
- Check light and dark appearance, larger text, right-to-left layout, VoiceOver and keyboard dismissal on both phone and tablet.
- Switch profiles during streaming and approval. Confirm keys, files, bot messages and browser data stay in their original profiles.
- Stop a group halfway through a round. Retry an earlier reply and confirm the old branch, task IDs and author IDs remain visible after relaunch.
- Try a corrupted download, duplicate filename and malformed catalog. Confirm existing files survive.
- Confirm denied tools do not modify memory. Check the three-child delegation limit and cancellation.

## Complete the remaining systems

- Deliver the implementation gates in the [product plan](Docs/ProductPlan.md): runtime pairing and durable events, scoped host-enforced tools, persisted bot deployments, provider sign-in, live voice, App Intents, workspace access, storage controls, and a compatible OS runtime.
- Add bounded read-only IPA inspection and typed host jobs for heavy firmware/repository analysis. Do not promise arbitrary IPA installation in the general app.
- Verify the Studio editor and parser on a signed device. Add line diagnostics, project builds and export. Verify a sample project on hardware. Treat additional language runtimes as separate packages.

The current app is a native control surface with local chat, agent/group features, a foreground connector, and a dynamic registry image downloader. It is not yet the durable remote agent and OS workspace described in the product goal.

## Product plan

Use [Docs/ProductPlan.md](Docs/ProductPlan.md) as the source for the target UX flow, host boundary, 1.0 implementation gates, icon direction, and research basis. Keep the five requested destinations: Chat, Agents, Bots, Activity, and Library.

## Release evidence

Keep device results separate from [Actions runs](https://github.com/user01816362/Tact/actions). Follow [release operations](Docs/Releases.md) to verify artifacts before tagging.
