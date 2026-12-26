---
title: "Tact release criteria"
date: 2026-12-26
last_updated: 2026-12-26
version: 1.0.0
status: development
audience: [engineering]
---

# Tact release criteria

> **BLUF:** Target version 1.0.0 remains in development. Use nightlies for integration. Record the commit, device, signing configuration and observed result for each release check.

**Contents**

- [Verify the current app](#verify-the-current-app)
- [Complete the remaining systems](#complete-the-remaining-systems)
- [Release evidence](#release-evidence)

## Verify the current app

- Sign a nightly, retain its widget and verify the shared App Group. Repeat without shared access and confirm the app still opens.
- Check light and dark appearance, larger text, right-to-left layout, VoiceOver and keyboard dismissal on both phone and tablet.
- Switch profiles during streaming and approval. Confirm keys, files, bot messages and browser data stay in their original profiles.
- Stop a group halfway through a round. Retry an earlier reply and confirm the old branch, task IDs and author IDs remain visible after relaunch.
- Try a corrupted download, duplicate filename and malformed catalog. Confirm existing files survive.
- Confirm denied tools do not modify memory. Check the three-child delegation limit and cancellation.

## Complete the remaining systems

- Add native provider adapters, supported sign-in flows, model fallback, voice transcription and optional delayed sending.
- Add durable host jobs for schedules, network pairing, isolated operating systems and persistent browser automation. Verify reconnects cannot repeat external writes.
- Connect the compiler to an editor, diagnostics and project export. Verify a sample project on hardware. Treat additional language runtimes as separate packages.
- Add usage accounting, data export, storage quotas and recovery checkpoints. Verify schema upgrades against prior archives.

## Release evidence

Keep device results separate from [Actions runs](https://github.com/user01816362/Tact/actions). Follow [release operations](Docs/Releases.md) to verify artifacts before tagging.
