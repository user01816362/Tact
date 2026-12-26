---
title: "Tact contributor instructions"
date: 2026-12-26
last_updated: 2026-12-26
version: 1.0.0
status: development
audience: [engineering]
---

# Tact contributor instructions

> **BLUF:** Build exclusively on GitHub Actions. Keep this Mac free of build products and downloads. Run only lightweight checks locally.

**Contents**

- [Before pushing](#before-pushing)
- [After pushing](#after-pushing)

## Before pushing

1. Read the [architecture](Docs/Architecture.md) and [release criteria](plan.md).
2. Keep views in feature folders and shared logic in Core. Use Swift 6 and public iOS 27 APIs. Preserve existing archive decoding.
3. Update the relevant guide with the behavior change. Explain unusual decisions in source comments. Keep secrets out of source, logs and shared widget data.
4. Run `bash Scripts/check.sh` and inspect `git diff --cached`. This checks syntax, workflow YAML and whitespace. Type checking belongs to CI.

## After pushing

Use [release operations](Docs/Releases.md) to follow the run through publication. Do not generate Xcode projects, install dependencies, resolve packages, archive, launch simulators or download artifacts on this Mac. Report any unverified behavior explicitly.
