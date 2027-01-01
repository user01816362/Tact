---
title: "Skills, automation and team review"
date: 2027-01-01
last_updated: 2027-01-01
version: 1.0.0
status: development
audience: [users, engineering]
---

# Skills, automation and team review

Open **Skills** from an agent or bot profile or the Plugins screen. The current profile and selected identity own each installation.

## Teach a procedure

1. Choose **Create skill**, import a SKILL.md file or **Browse skills**. Browse reads a public GitHub repository. Replace the repository name with another owner/repository and tap **Load catalog** to switch sources.
2. Review the instructions, intended identity, license and source before installing. Repository previews use the selected commit. The catalog compares the skill file’s Git blob ID so unrelated repository edits do not trigger update notices. A matching name replaces the current version only after you confirm.
3. Type `/skill` in a private conversation, select an enabled skill and append the task. Only the selected procedure is included. Tool requests on that turn require approval even under automatic access.
4. Open the installed skill to disable it, edit it, check its source or restore an earlier version. Tact retains up to five previous versions per installation. A local edit becomes a private copy. Restoring the sourced version restores its update link.

Tact supports a text subset of the [Agent Skills format](https://agentskills.io/specification). Use a lowercase name with single hyphens, a description and a Markdown body of up to 32 KiB. Import accepts up to 64 KiB. The reader handles simple scalar fields and folded descriptions. Browse looks for directories named after their skill. Supporting files and scripts are excluded. Public API limits apply. The profile holds up to 128 installations. Each installed skill and its history use a separate protected record. Routine chat saves reuse those records. Profile backups still include the full skill library.

## Automate a task

**Scheduled messages** supports hourly, daily, weekly and one-time tasks. A scheduled skill pins its version and runs without tools. A different version requires rescheduling. A separate **Allow workspace reads** option is available for tool-capable models with automatic file access. It allows listing and reading workspace files only. The provider can receive their contents. Existing schedules keep tools off. Pausing removes the schedule from pending counts and skips missed repeats. If workspace access is revoked, the editor explains that rescheduling will disable reads. Resuming a missed one-time task schedules it one minute ahead.

iOS controls background execution. For an independently running prompt or page monitor, use [Mac deployments](HostJobs.md). Host jobs have their own lifecycle and provider account. Pausing a local bot does not pause a remote job.

## Review work together

Choose **Peer review** in a group menu, select two different active bots, and describe the acceptance criteria. The writer drafts the answer and the reviewer checks it. A first-line REVISE requests one revision and a second review. An ambiguous verdict ends automation. Only a person can accept the draft. Acceptance records its message ID and never publishes work. Each completed stage is saved. A stopped run does not automatically restart.

**Shared tools** enables up to two rounds of read-only tool requests per speaker, subject to the identity’s budget and model capabilities. The available data covers the current discussion branch and shared notes. A chat-only identity gets no tool calls. Use private assignments for files and connected services.

## Read the transcript

Expand a running action to inspect progress, or open the completed action summary. Approvals and errors remain visible. The Thinking timer uses provider reasoning events and keeps their contents out of the transcript. Providers without a signal show ordinary progress. Long code blocks have an expandable preview. Use fenced diff or patch blocks for changes. Copy includes the entire block.

## Check a release

Test two profiles with the same skill name, revoke a skill before resuming, roll back after an update and confirm a changed scheduled version blocks. Exercise both review verdicts and verify that an accepted message points to the correct draft. Compare worker pause state after reconnecting. Check long diffs, approvals and live streaming with VoiceOver and Arabic layout.
