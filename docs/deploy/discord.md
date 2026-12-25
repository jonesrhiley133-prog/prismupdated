# Discord in Prism

Settings › Discord (also under Settings › Integrations) has three parts.

## Fronting status in a channel (webhooks): works everywhere

Prism posts who's fronting to a Discord channel. It works from phones and
computers alike, with no bot and no Discord login in Prism.

1. In Discord: Edit Channel › Integrations › Webhooks › **New Webhook** ›
   **Copy Webhook URL**. You need "Manage Webhooks" in that server (you
   have it in your own).
2. In Prism: Settings › Discord › Fronting status in a channel › **Add a
   channel**, paste the link, pick how it looks, and tap **Send it now**.

Choose **one status message** (Prism keeps editing it; pin it in the
channel) or **a new message for every switch** (a switch log). Quick
corrections within a few seconds are sent once. Posts never ping anyone.

Anyone with a webhook link can post in that channel, so Prism keeps it in
the device's secure storage and never syncs it. Set each channel up on one
device: Prism posts when that device notices a switch, including ones
synced from your other devices. A switch made while Prism is closed is
posted the next time it opens.

## Rich Presence: who's fronting on your profile

Settings › Integrations › Discord › Presence (also Settings › Discord).
Your Discord profile shows, for example:

    Playing Prism
    The Starlight Constellation
    Currently fronting: Justin
    00:42 elapsed

It updates by itself when you log a switch. **It is off until you turn it
on**, and the screen shows a privacy preview of exactly what leaves your
device.

### Where it works

| Device | How | Status |
| --- | --- | --- |
| Linux, macOS | The Discord desktop app on the same computer (local IPC) | Works; tested against a stand-in Discord |
| Android | Discord's Social SDK, through the Discord app on the phone, or a linked account | Only in builds that include the SDK (below). Unconfirmed until it has worked on a real phone |
| iPhone | Discord's Social SDK needs a linked account there | Not built yet; Prism says so |
| Windows, web | — | Not available |

Discord has no web API that posts Rich Presence for an account, and
signing in with Discord (OAuth2) doesn't by itself allow it. On phones the
only official route is Discord's Social SDK. On Android (SDK 1.10+) it can
show presence **without** linking an account, through the Discord app
installed and signed in on the phone. With a linked account it goes straight
to Discord. Prism never asks for your Discord password and never reads
another app's tokens.

The Compatibility card in Prism lists what this device can do. Each item
says "Not confirmed yet" until it has actually worked on that device. A
failed update is shown as failed and retried; it's never shown as done.

### Templates and privacy

- **Templates:** "Fronting: names", "System + fronter", "How many", or your
  own two lines with `{system}` `{fronter}` `{cofronters}` `{count}` `{all}`.
- **Never share:** headmates who are left out, or shown as "Someone".
- Show or hide the system name (hidden by default), co-fronters and the
  duration. Turn emoji and pictures on or off, or add a button.
- **Pause sharing** clears the status until you resume. **Pause while Prism
  is locked** (on by default) clears it while the PIN or biometric lock is
  up. Turning sharing off clears it straight away.
- Sleep is never shown as fronting. Pictures only show for headmates with a
  PluralKit avatar, because Discord needs pictures that are on the web.

Only the lines in the preview go to Discord: no notes, history or other
Prism data.

### On a computer (Linux, macOS)

1. Go to <https://discord.com/developers/applications> › **New
   Application**. Its name is what your profile says you're "Playing" (for
   example "Prism" or "Fronting").
2. Copy the **Application ID** (General Information) into Prism's Presence
   screen, and turn on "Share fronting on Discord".
3. Keep the Discord desktop app open. Prism connects by itself, and
   reconnects with growing pauses (2 s up to 5 min) if Discord restarts.

- **Flatpak:** the Prism Flatpak can reach Discord's socket, including the
  Flatpak and Snap builds of Discord and Vesktop.
- **macOS:** the App Sandbox blocks the socket Discord uses. Rich
  Presence works in builds without the sandbox.

### On Android: adding the Social SDK to the build (maintainers)

Discord gives the Social SDK only to developers, so it can't be committed.
CI adds it at build time:

1. **Developer Portal** (<https://discord.com/developers/applications>):
   open your application › **Social SDK** › fill in the form to enable it.
   Then download the SDK from its **Downloads** page (it has
   `discord_partner_sdk.aar`).
2. **For account linking** (optional on Android): OAuth2 › Redirects ›
   add `discord-<your application id>:/authorize/callback`, and turn on
   **Public Client**. Prism does the whole sign-in in the app with PKCE, and
   asks only for `openid sdk.social_layer_presence`.
3. **Put the SDK somewhere private** that CI can download from. For
   example: a release asset in a *private* GitHub repository, with a
   fine-grained token that can read it.
4. **Repository secrets** (Settings › Secrets and variables › Actions).
   A GitHub secret holds at most 48 KB, so the SDK itself can't be one:
   - `DISCORD_SDK_URL`: the download link (the `.aar`, or Discord's zip).
     For a private GitHub release asset, use
     `https://api.github.com/repos/<owner>/<repo>/releases/assets/<asset id>`.
   - `DISCORD_SDK_TOKEN` (optional): sent as `Authorization: Bearer`.
   - `DISCORD_SDK_SHA256` (optional): pins the exact file.
5. **Repository variable** `PRISM_DISCORD_APP_ID`: your application id.
   It's built into the app, so people don't need their own, and it's the id
   account linking works with. Discord's sign-in returns to
   `discord-<id>:/authorize/callback`, which Android has to know when the
   app is built.

With the SDK present, Gradle builds `android/app/src/discordSdk`. That
holds the Kotlin bridge (`DiscordSdk.kt`) and the C++ bridge to
`discordpp.h`, built only for the ABIs the SDK ships. It also adds the
`AuthenticationActivity` return link (module `android/discord_auth`).
Without it, `src/discordStub` reports "Not in this build". Nothing else
changes.

How it behaves:

- No background service keeps Discord connected. Updates go out while
  Prism runs. The SDK's callbacks are processed every 50 ms while an answer
  is pending, about once a second while Prism is on screen, and not at all
  in the background.
- A call Discord doesn't answer within 20 seconds counts as failed, and is
  retried with backoff.
- Swiping Prism away clears the status.
- Tokens are kept in Android's Keystore-backed secure storage, refreshed
  before they expire, and revoked on **Disconnect Discord**.

What still needs checking on a real phone once the SDK is added: that
presence appears through the Discord app, the timer, pictures from links,
and the party size ("2 of 2"). Discord's docs disagree on whether
timestamps are seconds or milliseconds; Prism sends seconds, which both
readings accept. Account linking and the refresh flow also need checking.

### iPhone

Discord's Social SDK on iOS needs a linked account (no Discord-app route),
plus `discord-<id>` in `CFBundleURLSchemes` and `discord` in
`LSApplicationQueriesSchemes`. Prism doesn't build it for iPhone yet, so the
Presence screen there says it isn't available, and channel webhooks work
instead.

## Server widgets: your servers on Home

Shows each server's name, how many are online, who's in voice, and a Join
button. Add servers in Settings › Discord › Server widgets (paste an invite
link or the server ID), then **Add to Home**. Works on every device.

The server needs its widget on: Server Settings › Widget › **Enable Server
Widget** (anyone who manages the server can do it). Discord shares up to
about 100 online people in the widget.

Discord invite links (discord.gg/…) in posts, boards, journal entries and
chat also show as a card with the server and a Join button.
