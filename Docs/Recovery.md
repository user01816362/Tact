---
title: "Network retries and agent recovery"
date: 2026-12-27
last_updated: 2026-12-27
version: 1.0.0
status: development
audience: [users, engineering]
---

# Network retries and agent recovery

> **BLUF:** A short outage can trigger a bounded retry of the affected request. When a stream breaks after acceptance, Tact keeps any visible text and stops. Use Retry in a direct chat or Resume after a completed tool batch. Both actions require confirmation.

**Contents**

- [What retries](#what-retries)
- [What Resume restores](#what-resume-restores)
- [Device checks](#device-checks)

## What retries

**Table 1. Retry decisions.**

| Request | Automatic retry |
| --- | --- |
| Model discovery and incoming message polling | Temporary connection failures, timeouts, lost connections and HTTP 408, 429, 500, 502, 503 and 504 |
| Model generation, including delegation | Connection establishment failures and HTTP 408, 429 or 503 before the response is accepted |
| Outgoing bot message | None. An uncertain delivery must be checked with the recipient. |
| Tool execution | None. A model retry never wraps the tool loop. |

[RetryPolicy](../App/Core/Network/RetryPolicy.swift) allows up to three retries per request and up to 60 seconds of total backoff. The delay grows between attempts and includes jitter. Tact respects Retry-After seconds and HTTP dates, and the optional retry-after-ms hint. A delay beyond the remaining budget or an explicit `x-should-retry: false` header ends the request. The wait budget excludes network transfer time. Authentication, certificate and malformed response errors receive no automatic retry.

The policy draws on [HTTP retry semantics](https://www.rfc-editor.org/rfc/rfc9110.html#section-9.2.2), [Retry-After](https://www.rfc-editor.org/rfc/rfc9110.html#section-10.2.3) and the [LiveContainer request policy](https://github.com/user01816362/LiveContainer/blob/cf50daa901db6fa91392420026a00f33e65c31cb/LiveContainerSwiftUI/Utilities/Agent/Streaming/LCAgentLLMClient%2BErrorsAndRetry.swift). Providers can still charge for repeated requests.

## What Resume restores

A direct chat stores the endpoint and whether the request was text only. Retry replaces the incomplete response in the same turn. A direct tool-enabled run saves completed tool calls and results before each model request. The profile archive uses complete file protection. A recovery point includes the endpoint, tool inputs and results. File and memory contents may be present. Tact keeps the authorization header out of the archive. Clear the recovery point before sharing a device or removing sensitive data.

Retry and Resume require the same provider endpoint and model. Tact checks current permissions before reusing previously saved tool results. It replaces partial text for the unfinished model request. Completed actions are supplied as context. A streamed tool request requires the final `[DONE]` event. Before dispatching tools Tact checks the complete batch, validates tool permissions, rejects duplicate call IDs and identical repeated writes, then removes the checkpoint. If the app closes during a tool batch, check the resulting files before starting another run.

Completion, Stop, discarding the saved progress, sending another turn in the thread or deleting its history removes the recovery point. Private bot chats use the same recovery controls. Groups and external channel requests have no automatic resume after interruption. Local recovery does not keep a task executing after the app closes.

## Device checks

Active direct replies and group rounds request limited [background time from iOS](https://developer.apple.com/documentation/uikit/uiapplication/beginbackgroundtask(withname:expirationhandler:)). The system can decline or expire the request. Check a profile switch, device lock and relaunch separately. When time expires, Tact requests cancellation and preserves eligible recovery checkpoints. The app cannot continue executing after termination. A hosted workflow can continue independently.

1. Disable networking before a request. Confirm the timer appears. Stop during backoff and confirm there is no later send.
2. Disconnect after partial output and verify the reply stays visible. Restore connectivity and confirm a single Resume preserves the previous tool result.
3. Relaunch during a tool decision. Confirm no action executes automatically. Switch profiles and check the other profile has no access to the pending decision.
4. Disable file writes on an existing agent. Verify a request in an older conversation cannot write or replace memory through a disabled operation.

The [hosted regression checks](../Scripts/Checks/) cover retry timing, cancellation, lost connections during streaming, permission changes, interleaved arguments, truncated replies, duplicate writes, partial delegation and interrupted delivery.

## Interrupted reviews

For a single private tool request awaiting approval, Tact can save the proposed arguments with the turn. Use **Resume** to review the request again under the current permissions. Prior approval never carries over. Tact consumes the proposal before executing it. Multi-action batches, channel requests and work after delegated research do not receive this checkpoint. A changed login, provider or tool grant can prevent resumption.
