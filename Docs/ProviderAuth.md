---
title: "Provider sign-in"
date: 2027-01-01
last_updated: 2027-01-01
version: 1.0.0
status: development
audience: [users, engineering]
---

# Provider sign-in

Use **Settings → Providers** to connect a chat endpoint. OpenRouter and Hugging Face support direct sign-in. CLIProxyAPI account management requires an existing HTTPS server you administer.

## Direct connections

OpenRouter uses PKCE and a random loopback port and path. If the in-app Safari sheet fails to return, use the manual authorization code from the same attempt. Hugging Face uses device authorization. Review the discovered models and save the provider to keep the chat credential in Keychain.

## Connect a proxy account

1. Choose **CLIProxyAPI sign-in**. Enter the HTTPS origin without a path and the management key. Check the host before connecting.
2. Select a provider or enter a registered server plugin ID. The server determines which methods are enabled.
3. Check the destination domain and open the sign-in page. Follow the provider’s prompts. For a device grant, use the code on screen. For a loopback redirect such as Antigravity, keep Tact open. If automatic return fails, paste the complete callback URL from this attempt.
4. Wait for server confirmation. If a credential is saved but activation is pending, Tact keeps checking until activation or expiry. A connected account may still be quota limited. Close the Safari sheet to return to Tact. Minimize the management screen to resume from the movable button in this profile. Long-press the button to close. Minimizing preserves the pending transaction, but a dismissed Safari page may need to be reopened.
5. Choose **Configure chat provider** and enter the separate chat API key. Verify models and save. Connecting an account alone does not prove that inference works.

The management session expires after 15 minutes. Closing clears session state and requests cancellation of pending login on the server. Network failures can prevent cancellation. The server retains adopted accounts. Tact uses an ephemeral network session, rejects redirects on management requests and leaves provider tokens and routing on the server.

## Account health

| Control | Behavior |
|---|---|
| Refresh accounts and quota | Reads the last server observations. Optional minute checks run while the account view is active. |
| Check live quota | Requests new data through the advertised account quota plugin. The timestamp identifies the last successful check. |
| Renew credential | Asks the server to renew the selected credential after confirmation. |
| Sign in again | Starts recovery targeted to the account index. |
| Cooldown | Shows the server’s waiting period. Check again after expiry to confirm eligibility. |

No reported quota means the server supplied no usable reading. A management rate limit pauses checks according to Retry-After, with a one-minute fallback for HTTP 429. Tact does not reset routing cooldowns, import desktop credentials or run a proxy on the phone.

## Verification

Run the transcript checks on GitHub Actions. On a signed device, test a device grant and a browser grant against a disposable server account. Cancel during login, try a mismatched callback, switch profiles, resume after expiry and compare a live quota reading with the server. Confirm the chat key works independently after management closes.

## Protocol references

- [EasyCLIProxyAPI sign-in client](https://github.com/router-for-me/EasyCLIProxyAPI/blob/63bfdd33f9b193f0b2dfd8ff689aa3eb77c3db85/src/services/oauth.ts)
- [CLIProxyAPI v8 management API](https://github.com/router-for-me/CLIProxyAPI/blob/7579374b5a6bc70ab6c6c7999efeb835c3417f41/docs/management-api-v8.md)
- [Loopback redirects for native apps](https://www.rfc-editor.org/rfc/rfc8252.html#section-7.3)
- [OpenRouter PKCE](https://openrouter.ai/docs/guides/overview/auth/oauth)
- [Hugging Face OAuth](https://huggingface.co/docs/hub/oauth)
