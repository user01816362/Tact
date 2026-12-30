---
title: "Swift files and Tact Studio"
date: 2026-12-27
last_updated: 2026-12-30
version: 1.0.0
status: development
audience: [users, engineering]
---

# Swift files and Tact Studio

> **BLUF:** Both packages edit Swift files and report syntax errors. Studio adds a compiler check and experimental ARM64 object export. Test the signed installation before using it with agents.

**Contents**

- [Edit a Swift file](#edit-a-swift-file)
- [Test Studio](#test-studio)
- [Compile a Swift library](#compile-a-swift-library)
- [Hosted projects](#hosted-projects)
- [Package a compiler](#package-a-compiler)
- [Compare developer workflows](#compare-developer-workflows)

## Edit a Swift file

**Check syntax** uses [SwiftSyntax 604.0.0](https://github.com/swiftlang/swift-syntax/releases/tag/604.0.0) to report up to 20 errors as line and UTF-8 column pairs. The Studio frontend runs after the parser passes. These checks do not resolve types. An approved syntax tool can send diagnostic text containing source fragments to the model.

1. In **Library**, tap **+** and choose **New Swift file** or **Import file**. Enter a name such as `Notes`. Tact supplies the Swift extension.
2. Edit up to 64 KiB of UTF-8 text. Choose **Save** to write to the active profile. Tact refuses to overwrite an existing file when creating one.
3. Reopen the file or select a Swift file in an agent’s workspace. If another writer has changed it, copy the edits before reopening.

## Test Studio

Open **Settings → Developer tools → Check for Studio**. If the release includes Studio and TCToolchain, tap **Install Studio** to hand the official IPA URL to [AltStore](https://github.com/altstoreio/AltStore/blob/develop/AltStore/SceneDelegate.swift). Confirm signing and installation there. Back up profile data before replacing an existing installation. The app never loads a downloaded framework into the running process.

Alternatively, download the [Studio IPA and checksum](https://github.com/user01816362/Tact/releases/tag/compiler). Verify the checksum before signing. Preserve the framework, plugin libraries and widget extension. Open **Settings → Developer tools**. The listed SDK identifies the compiler build environment. No device SDK is included.

1. Tap **Test compiler**. This checks the loaded bridge version and asks the Swift frontend to accept a valid sample and reject an invalid one.
2. Open a Swift file. Tap **Check syntax**. A successful parse says nothing about type errors or whether dependencies can link.
3. To test an agent, select **Ask each time** and request a syntax check on a file in that agent’s workspace. Inspect the file name before approving. The provider receives the result. A separately approved file read can send source to that provider.

[StudioFrontend](../App/Core/Compiler/StudioFrontend.swift) serializes checks across profiles. It loads only the bundled binary, supplies fixed arguments and removes the temporary file after the call. The frontend runs in the app process. Cancellation can discard the result after a call returns. A compiler fault can terminate the app. Test on a signed device before relying on it.

## Compile a Swift library

In Studio open **Settings → Developer tools → Build Swift project**. Select a trusted source folder with 1–32 visible Swift files, each up to 64 KiB, and a matching iPhoneOS SDK folder from your Xcode installation. Include all dependencies in those files or use SDK modules. Subdirectories and package manifests receive no special processing.

Tap **Compile Swift library**, then **Export object file** before leaving the screen. The frontend compiles the files together as one module for ARM64 iOS 27. Tact checks the Mach-O header and removes temporary inputs. For a source-only app, enable **Build unsigned IPA**, enter a unique bundle identifier and supply one `@main` entry point. Studio calls the bundled linker, checks the ARM64 executable and packages it with a generated Info.plist. Resources, extensions and external packages are unsupported. Sign the exported IPA outside Tact before installing it. GitHub uses Xcode’s frontend and linker to build a fixture, then checks the ZIP, executable permissions, architecture and bundle ID. This does not exercise the embedded LLD binary. The embedded framework, memory use and Files access still need signed-device validation.

**Build history** in the project screen shows up to 50 recent results for this profile, with the SDK folder name, time, duration and failure stage. Clearing history removes these records. Exported files remain wherever you saved them.

## Package a compiler

Use the [compiler workflow](../.github/workflows/toolchain.yml) on GitHub Actions. Leave reuse off after changes to the compiler, plugins or build SDK. This builds the latest stable Swift release with Clang and LLD. For app-only changes, enable reuse to refresh Studio without rebuilding the compiler.

[Restore](../Tools/Compiler/reuse.py) reads the current repository’s compiler release, downloads by asset ID and compares both GitHub digests and the checksum file. These checks share a trust source. Archive validation rejects unexpected roots, links, duplicates and expansion over 1 GiB. The first rename migrates the pinned Swift 6.4.4 archive on Actions, verifies its original signature, updates the framework, executable, install name and metadata, and signs the new bundle before packaging. Subsequent reuse preserves the new archive bytes. The restored framework must match the latest Swift release and iOS deployment target. Signature, exported symbols, device architecture, resources and plugins are checked before packaging. A mismatch stops publication. Run a source build to update the framework.

The [bridge](../Tools/Compiler/Bridge/) exposes the compiler entry points. The [link input reader](../Tools/Compiler/link_inputs.py) collects build products. The [packager](../Tools/Compiler/package.sh) preserves the original ZIP bytes on reuse. See [release operations](Releases.md) for channel behavior.

## Compare developer workflows

**Table 1. Source review on 2026-12-27.**

| Reviewed source | Observed behavior | Tact decision and remaining work |
| --- | --- | --- |
| [Swipterm b796a13](https://github.com/swipt-automation/Swipterm/tree/b796a13bf203146158cf5a213c10cfc81ed05375/Swipterm/Darwin) and [terminal installation](https://github.com/swipt-automation/Swipterm/commit/30de019d17) | Separate installed and available tools. Run installation with progress and cancellation tied to the runtime. | Report bundled components and run a device test. A terminal, guest provisioning and runtime lifecycle are separate work. |
| [Appwright 1bc4ef3](https://github.com/blackpaw-studio/appwright/tree/1bc4ef31494c67aecc2c69fdc706c04ce4c3247a/host/EditRunKit/Sources/EditRunKit/Build), [prebuilt dependencies](https://github.com/blackpaw-studio/appwright/pull/23) and [project settings](https://github.com/blackpaw-studio/appwright/pull/26) | Serialize compiler calls, validate reuse inputs, separate build failures and support per-project icons and property lists. | Serialize parsing and verify published compiler reuse. Project settings, SDK resolution, file and line diagnostics, incremental builds and export are still missing. |

These comparisons cover source behavior. They establish no performance or reliability ranking.

## Hosted projects

Enable **Allow manual workflow runs** in GitHub connections. Choose a trusted dispatchable workflow and confirm its branch or tag. GitHub builds the checked-in revision with default inputs. Local files stay on the phone.

For a private agent or bot, also grant **Run workflow** and start a new chat after connecting. Supply the workflow path, for example `.github/workflows/build.yml`, and the branch or tag. Tact checks the first 20 workflows and requires approval even in automatic mode. GitHub resolves the ref when the job starts. The workflow may use secrets, publish assets or incur charges.

Once accepted, the job runs on GitHub independently of Tact. Open **Activity → Run details → GitHub Actions** for the saved run. Reconnect the same repository for that identity after relaunch. The open screen refreshes status every 30 seconds while active until completion. Expand the action in chat and tap **Open on GitHub** to check progress after reopening the app. Stopping the chat does not cancel the hosted job. If confirmation is missing, check the repository’s Actions history before retrying.
