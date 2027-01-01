---
title: "Host jobs"
date: 2026-12-31
last_updated: 2026-12-31
version: 1.0.0
status: development
audience: [users, engineering]
---

# Host jobs

A Mac running macOS 26 or later can run approved prompts while the iPhone is offline. Each submission belongs to one profile and one agent or bot. A dedicated macOS login owns the files and provider account. Anyone with shell access to that login can read its credentials, tasks and results. Use a separate account for each trust boundary. The UUID directories organize records within the account.

## Install the worker

1. In the same trusted GitHub Actions run as the app, find **Tact-worker-macOS**. Extract the archive matching the Mac architecture. This is an ad hoc signed development binary. Verify its origin and follow your Mac’s software policy.
2. In that directory, run `bash install.sh` under the intended login. The first invocation creates an empty configuration and exits. Edit `~/.tact-worker/config.json` locally. Keep the directory at mode 700 and the file at 600.
3. Set `endpoint` to a full HTTPS chat completions endpoint, `model` to its exact model ID and `token` to a dedicated API key. The worker expects nonstreaming responses and sends a completion limit of 1,024 tokens. Keep `pages` empty unless you explicitly approve the host reading specific public URLs. Never include passwords, credentials or private resources in URLs.
4. Run `bash install.sh` again. The [user launch agent](https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/ScheduledJobs.html) requests a check every minute. The Mac must be awake and the user logged in. A completed check writes a heartbeat. It does not verify provider credentials.
5. Connect that identity over SSH with its pinned host key. Use a host shell. Choose **Host jobs** in the console or Activity. Verify the hostname, check time, endpoint and model before submitting a small test.

## Review work

Choose one to 24 runs or explicitly enable **Repeat until stopped**. Continuous jobs can incur ongoing charges and keep the latest 24 results. The first starts on a worker check. The updated worker supports 15 minutes, 30 minutes, one hour, six hours or a day between completions and the next eligible check. Older workers keep hourly checks. The bot profile shows **Deployments** for a connected SSH host. Pause and resume require confirmation from the worker. Pause prevents future runs and leaves requests already sent in flight. Pausing during a page fetch releases the pending run before inference so resuming can retry that check. Stop is permanent. Review the exact instructions and prompt. The job sends no previous conversation, agent tools or phone credentials. The SSH command carries an encoded payload that can be visible to host process inspection or logging. Never include secrets.

For a change trigger, select a host-approved public URL. The host fetches up to 512 KiB of UTF-8 HTML, JSON or plain text without cookies, redirects or script execution. For HTML, WebKit extracts main text from an inert template, excluding forms, scripts and hidden elements. The first 12,000 bytes of the extracted content go to the model on the first check and when the digest changes. Every check consumes one scheduled run. The phone’s live WebKit page and saved cookies stay on the phone.

Reconnect to the same host, profile and identity. Use **Refresh** and **Load results**. Each run has an ID and an ordinal. **Continue from the previous result** includes the most recent retained model result from this job in the next provider request. The option is off by default. The client fetches one record per cursor. The worker claims each ordinal before contacting the provider. A request still marked running after ten minutes becomes interrupted. Failed and interrupted jobs stop. Verify remote state before resubmission after a connection loss.

## Refresh and alerts

Choose **Host jobs → Refresh Activity** after a successful connection.

| Choice | Behavior |
| --- | --- |
| Manual | Check when opening the screen or pressing Refresh. |
| While open | Also check about once a minute in the foreground. |
| Include background | Also request an iOS refresh using the existing scheduled prompt task. |

Background checks only request the job list. A check requires the original login, an unlocked device and time granted by iOS. Tact requests a check in 15 minutes unless an earlier scheduled prompt is due. [Apple controls the actual launch time](https://developer.apple.com/documentation/backgroundtasks/bgtaskrequest/earliestbegindate). SSH credentials remain in memory. Quitting Tact or forgetting the login ends automatic checks. A Mac worker continues independently.

The first report establishes a baseline. Subsequent automatic checks compare opaque job and run identifiers and phases. Enable task notifications in Settings for completion and failure alerts. A check coalesces changes per connection and gives failures priority. Tap the notification to open Host jobs while the same connection exists. Alerts omit commands, prompts and results. Reconnect and open Load results to inspect runs that finished between checks.

## Stop and remove

**Stop future runs** blocks later requests. A request already sent can finish and incur charges. Changing the bot or deleting its chat on the phone does not revoke an independent host job. Stop jobs before deleting their owner. Run `bash install.sh stop` in the extracted directory to unload the worker and remove its launch agent. The binary, config and job records remain in `~/.tact-worker`. Review and archive completed records before removing them. Each scope supports 100 stored jobs.
