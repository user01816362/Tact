---
title: "System images"
date: 2026-12-26
last_updated: 2026-12-26
version: 1.0.0
status: development
audience: [users]
---

# System images

> **BLUF:** Library downloads optional system archives. You can inspect, share or delete a verified file. Tact currently has no Linux execution engine. Installing a compiler bundle does not start a Linux system.

**Contents**

- [Download Alpine](#download-alpine)
- [Add a direct file](#add-a-direct-file)
- [Publish a catalog](#publish-a-catalog)
- [Recover from an error](#recover-from-an-error)

## Download Alpine

Open **Library → System images**. Tact reads the [official ARM64 catalog](https://dl-cdn.alpinelinux.org/alpine/latest-stable/releases/aarch64/latest-releases.yaml), selects the current stable mini root filesystem and shows the version, size and digest. Tap **Download root filesystem**. Tact checks the file length and SHA-256 before copying it into this profile’s Library.

## Add a direct file

Choose **Add source → Direct file**. Supply a name, HTTPS URL and the publisher’s 64-character SHA-256 value. Use a URL ending in a filename. Embedded credentials and query parameters are unsupported. Save, open the source and tap **Download and verify**.

## Publish a catalog

Choose **JSON catalog** and supply the HTTPS location of an array. The following example shows the shape. Replace both sample values before publishing.

```json
[
  {
    "name": "Example ARM64",
    "url": "https://example.org/rootfs.tar.gz",
    "sha256": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
  }
]
```

Each catalog can contain 1–100 items with distinct digests and must fit in 1 MiB. Pull to refresh. A digest supplied by the catalog detects mismatched bytes. It cannot establish the publisher’s identity. Check the source and destination before downloading.

## Recover from an error

If a digest changes, verify it with the publisher before updating the source. If a filename already exists, export or delete the old copy before retrying. Removing a source leaves its files in Library.

The [catalog reader](../App/Features/Systems/ImageSource.swift) and [Alpine reader](../App/Features/Systems/AlpineRelease.swift) define the accepted inputs.
