---
title: "System images"
date: 2026-12-26
last_updated: 2026-12-31
version: 1.0.0
status: development
audience: [users]
---

# System images

> **BLUF:** The system catalog searches official registry metadata and fetches current tags. A selected Linux ARM64 image is downloaded as an OCI archive and checked against the registry’s SHA-256 descriptors before it appears in the active profile’s Library.

**Contents**

- [Export and verify a transfer](#export-and-verify-a-transfer)
- [Choose a distribution and version](#choose-a-distribution-and-version)
- [Understand what downloads](#understand-what-downloads)
- [Add a direct file](#add-a-direct-file)
- [Publish a custom catalog](#publish-a-custom-catalog)
- [Recover from an error](#recover-from-an-error)
- [References](#references)

## Export and verify a transfer

Open **Operating systems → Saved images** for files at the root of the current profile’s Library. In an agent or bot folder, long-press an image and choose **Image file**. Export the file and calculate its SHA-256. Share the checksum separately and compare it on the receiving device. This digest covers the complete archive. A registry manifest digest identifies a different object. Matching checksums establish file integrity only. These files do not include a running machine’s state.

## Run a selected tag on a server

Choose a fetched tag, then **Run on server**. Check the SSH destination, image and generated container name. The server pulls the current tag for its own architecture and starts a container with networking disabled. Use a trusted image with a shell and sleep utility. The server needs Docker access and uses its own credentials. A tag can change after selection. This operation is independent of the local archive. If confirmation is lost, look for the generated name before retrying. Choose the running container from the SSH console and start a new private chat. Manage shutdown and removal on the host.

## Choose a distribution and version

Open **Profile menu → Settings → Operating systems**. Tact searches Docker Hub’s official-image index and displays the repository names and descriptions returned by the provider. The initial query is `linux`; replace it with another search term to find more results. Open a repository to fetch its current tags, then choose a version from the menu. Search results can cover different image types; Tact confirms Linux ARM64 support in the selected image manifest before download.

If a later page fails, Tact keeps the results already received and marks the list as incomplete. Pull to refresh or narrow the search.

There is no global authoritative index for every operating system image across all registries. Add a public Docker Hub or GitHub Container Registry repository under **Saved registry sources** when it is not discoverable through Docker Hub search. When Docker Hub publishes platform metadata for a tag, Tact omits it if Linux ARM64 is absent; tags without platform metadata remain visible and are checked against the actual manifest when downloaded. Tags are publisher-controlled and may change over time.

## Understand what downloads

Tap **Download OCI archive** to fetch the selected image manifest, configuration and layers. Tact checks each blob’s declared size and SHA-256 digest, checks the image configuration is Linux ARM64, and packages the verified content in an OCI image layout archive. Images larger than 8 GB are rejected; Tact checks available storage before starting.

The archive is saved in the active profile’s Library. Use **Export OCI archive** to pass it to a compatible host or tool. Tact does not boot a Linux kernel or run the selected OS on iPhone. Image storage and OS execution are separate capabilities.

## Add a direct file

Choose **Add file or catalog → Direct file**. Supply a name, HTTPS URL and the publisher’s 64-character SHA-256 value. Use a URL ending in a filename. Embedded credentials and query parameters are unsupported. Save, open the source and tap **Download and verify**.

## Publish a custom catalog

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

Each catalog can contain 1–100 items with distinct digests and must fit in 1 MiB. A digest supplied by the catalog detects mismatched bytes; it does not establish who published the catalog. Check the source and destination before downloading.

## Recover from an error

If a registry has no ARM64 tag, choose another version. If a digest changes, Tact stops the download. If the same manifest is already in the Library, the existing archive remains in place. Removing a custom source leaves downloaded files in the Library.

The [registry catalog](../App/Core/Systems/OperatingSystemCatalog.swift), [OCI downloader](../App/Core/Systems/OCIImageArchive.swift), and [custom source reader](../App/Core/Systems/ImageSource.swift) define accepted inputs and verification.

## References

- [Docker Hub search and repository APIs](https://docs.docker.com/reference/api/hub/latest/)
- [Docker Hub list repository tags](https://docs.docker.com/reference/api/hub/latest/operations/ListRepositoryTags/)
- [OCI image layout specification](https://github.com/opencontainers/image-spec/blob/main/image-layout.md)
- [OCI Distribution HTTP API](https://distribution.github.io/distribution/spec/api/)

## Install on a server

After fetching registry versions, choose a tag and **Install on server**. Pick a connected host and confirm its name and image. Docker pulls the host-compatible image directly and returns its image ID. This requires Docker on the SSH host. No manual archive transfer or container launch is required. **Run on server** separately pulls and starts a container. The local archive option saves files without starting a guest.

**Managed containers** lists labeled remote containers for this profile and identity. Confirm the host and container name before starting or stopping one. Tact checks the full container ID, workspace label, state and offline network mode on the server. Older unlabeled containers remain under host administration. This requires a connected Docker host.

## Local Linux

The experimental **Local Linux** screen accepts a raw little-endian RV32IMA Linux Image built for machine mode, without an MMU or compressed instructions, with a built-in initramfs. The interpreter provides 64 MiB RAM, a serial console, a timer and a shutdown register. The [Linux boot convention](https://docs.kernel.org/arch/riscv/boot.html) passes hart zero and a device tree. The board targets the [minimal RV32 platform](https://github.com/cnlohr/mini-rv32ima). ARM64 OCI layers, ZIP files and ordinary PC disk images cannot boot here.

Choose **Settings → Operating systems → Local Linux** or open the agent or bot’s profile for a private installation. Import a raw Image or choose a saved direct source with a pinned SHA-256. Boot, enter serial input and save a snapshot before leaving. Restart reloads the original image. Restore checks the image digest and snapshot checksum. The interpreter has no host mounts, networking or JIT. Snapshots include RAM and may contain sensitive text.

**Run local Linux** is a separate optional tool for private chats. Every call requires approval. Boot replaces the chat snapshot. Continue advances the guest. Input adds a serial line. A call runs at most 20 million instructions and returns up to 12,000 bytes of untrusted output to the provider. A saved chat state takes roughly 64 MiB. Removing the guest removes all of its snapshots. CI uses a pinned test image and requires a shell response. The image is never bundled in Tact or the compiler.
