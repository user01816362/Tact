---
title: "Release operations"
date: 2026-12-26
last_updated: 2026-12-28
version: 1.0.0
status: development
audience: [engineering]
---

# Release operations

> **BLUF:** GitHub Actions builds Tact. The app workflow produces the unsigned IPA. A separate manual workflow produces the iOS compiler and optional Studio package. Check the source commit and assets before distributing a release.

**Contents**

- [Choose a workflow](#choose-a-workflow)
- [Monitor a build](#monitor-a-build)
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

## Package the compiler

Choose **Tact iOS compiler** in Actions. Select the Studio, XCFramework and publish options as needed. The workflow resolves the current Swift release, builds the host tools, cross-compiles Swift, Clang and LLD for ARM64 iOS, then packages the framework, plugin libraries and compiler resources. Studio embeds the framework before signing.

The [compiler scripts](../Tools/Compiler/) adapt [LiveContainer’s build pipeline](https://github.com/user01816362/LiveContainer/blob/cf50daa901db6fa91392420026a00f33e65c31cb/.github/workflows/build-toolchain.yml) under the [included license](../Tools/Compiler/LICENSE). Inspect the release tag and source patch logs if an upstream change breaks the build. The earlier Docker assets are unrelated to this compiler.

For an app-only refresh, choose **Reuse the published framework**. Follow the [Studio guide](Compiler.md) for validation and device checks. Running Python also requires an embedded interpreter, standard library and compatible packaged extension modules.[^python]

## References

[^python]: [Python documentation, using Python on iOS](https://docs.python.org/3/using/ios.html), accessed 2026-12-26.
