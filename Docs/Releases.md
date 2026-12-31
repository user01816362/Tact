---
title: "Release operations"
date: 2026-12-26
last_updated: 2026-12-29
version: 1.0.0
status: development
audience: [engineering]
---

# Release operations

> **BLUF:** GitHub Actions builds Tact. The app workflow produces the unsigned IPA. A separate manual workflow produces the iOS compiler and optional Studio package. Check the source commit and assets before distributing a release.

**Contents**

- [Choose a workflow](#choose-a-workflow)
- [Monitor a build](#monitor-a-build)
- [Test a signed build](#test-a-signed-build)
- [Package the compiler](#package-the-compiler)
- [References](#references)

## Choose a workflow

**Table 1. Build inputs and outputs.**

| Trigger | Result |
| --- | --- |
| Pull request | Archive check and temporary artifact |
| Push to main, scheduled run or manual main run | Nightly prerelease with IPA and digest |
| Version tag beginning with v | Tagged release with generated notes |
| Manual compiler run | Framework archive, optional XCFramework and optional Studio IPA |

Read [the app workflow](../.github/workflows/build.yml) and [compiler workflow](../.github/workflows/toolchain.yml) before changing triggers. The version in [project.yml](../project.yml) is the development target. A stable release requires a deliberate tag.

The [nightly channel](https://github.com/user01816362/Tact/releases/tag/nightly) and compiler channel use fixed tags `nightly` and `compiler`. Their release notes identify the run, attempt and commit. Each new publication replaces the channel assets. The compiler channel uses stable names even when Swift changes. Omitted optional outputs are retired. Historical builds remain identifiable in Actions.

## Monitor a build

Run the following from the repository. Replace the example run number with the one for the intended commit.

```bash
gh run list --limit 6
gh run watch 51947802673 --exit-status
gh run view 51947802673 --log-failed
```

The **groups** job runs [Swift group checks](../Scripts/verify-groups.sh) on a separate Ubuntu runner while Xcode is queued. It checks member selection, routing, branch history, delivery decisions, decoding, browser IDs and workspace path isolation. The Xcode job repeats the group scenarios alongside inbox, provider and tool tests. Publication requires both jobs to pass.

Confirm the group, archive and publish jobs succeeded. Compare the source commit with the release notes. A green archive cannot establish device signing, microphone behavior or widget provisioning. Retain the app extension when signing. The app and widget require the same App Group for activity snapshots.

## Test a signed build

Record the commit, device, iOS version and signing method. Compare cold launch, peak memory and transcription time on the same phone with the previous nightly. Use a fixed recording duration and repeat three times. Record failures separately from timings.

- Check default Apple dictation before and after switching models. Deny microphone access, restore it, then cancel recording and switch profiles. Confirm no transcript reaches the other profile.
- Import a compatible Core ML file and an incompatible one. In Airplane Mode, confirm the compatible model transcribes and leaves an editable draft. Delete the selected model and confirm Apple dictation returns.
- Verify OpenRouter cancellation, expired codes, account verification and provider changes. Check VoiceOver labels and Arabic layout at accessibility text sizes.
- Schedule one foreground and one background request. Check locked-device deferral, expiration, duplicate prevention, and the Activity receipt after reopening.

Record the commit, IPA checksum, signing method, device model, iOS build and test date. Mark each scenario passed, failed or blocked. Use disposable accounts and redact credentials and private chat content from failure reports.

**Table 2. Physical device acceptance checks.**

| Scenario | Expected result |
| --- | --- |
| Open the browser from a cold launch, dismiss it, reopen it and return from the background | No crash or blank controls. A cookie set on a test site for one identity is absent for a second identity. |
| Deny microphone access, then allow it in Settings. Dictate with system language and a second supported language | Denial leaves the draft intact. When permitted, the meter responds and editable text appears inline. With automatic sending off, stopping leaves the message unsent. |
| Read a reply aloud, stop it and start dictation during playback | Playback stops before recording. Manual reading works with automatic reading off. |
| Select remote transcription and decline the upload | No audio leaves the device. Check the test provider’s request log. |
| Try light and dark appearance, large accessibility text, Arabic and English, portrait and landscape | The keyboard leaves the composer reachable. VoiceOver identifies each control. Long replies, menus and approval details remain readable. |
| Use a test SSH server and jump host. Change one pinned key at a time | A mismatched key blocks the command. Correct keys allow a harmless command such as `pwd`. |
| Require network mode none for a bridge container and then for an isolated container | The bridge attempt stops before execution. The isolated target returns its own working directory. |
| Forget and reconnect SSH and GitHub, then revisit a previously approved private chat | The old chat cannot use the replacement connections. A new chat with the relevant grant can request approval. |

## Package the compiler

Choose **Tact iOS compiler** in Actions. Select the Studio, XCFramework and publish options as needed. The workflow resolves the current Swift release, builds the host tools, cross-compiles Swift, Clang and LLD for ARM64 iOS, then packages the framework, plugin libraries and compiler resources. Studio embeds the framework before signing.

The [compiler scripts](../Tools/Compiler/) adapt [LiveContainer’s build pipeline](https://github.com/user01816362/LiveContainer/blob/cf50daa901db6fa91392420026a00f33e65c31cb/.github/workflows/build-toolchain.yml) under the [included license](../Tools/Compiler/LICENSE). Inspect the release tag and source patch logs if an upstream change breaks the build. The earlier Docker assets are unrelated to this compiler.

For an app-only refresh, choose **Reuse the published framework**. Follow the [Studio guide](Compiler.md) for validation and device checks. Running Python also requires an embedded interpreter, standard library and compatible packaged extension modules.[^python]

## References

[^python]: [Python documentation, using Python on iOS](https://docs.python.org/3/using/ios.html), accessed 2026-12-26.

## Runtime checks

The worker check verifies event pagination and WebKit text extraction. The guest check exercises timer wakeup, serial output and snapshot restoration, then requires a default boot to the Buildroot login prompt. A second boot of that pinned fixture starts a test shell and must return the command result. Only the CI harness defines `GUEST_BOOT_TEST`. A serial echo alone fails. Inspect the CPU registers and serial tail in the failed step before changing the interpreter. An archive can succeed while these checks block publication.
