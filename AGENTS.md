---
title: "Working on Tact"
date: 2026-12-26
last_updated: 2026-12-26
version: 1.0.0
status: active
---

# Working on Tact

> **BLUF** Run only lightweight checks on this Mac. GitHub Actions owns every build.

Run `bash Scripts/check.sh` before pushing. Never generate the project, resolve packages, build, archive, start simulators or download build artifacts locally. Inspect remote diagnostics through GitHub Actions.

Use Swift 6 and public iOS 27 APIs. Keep views in their feature and move shared state or transport into Core. Use system appearance, native controls and clear action labels. Keep credentials out of logs, history and source. Update the plan and user documentation when behavior changes.
