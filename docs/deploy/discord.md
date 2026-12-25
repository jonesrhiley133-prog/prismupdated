# Discord in Prism

Settings › Discord has three parts.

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

Your Discord profile shows "Playing Prism · Fronting: 🌿 Ivy, Sol" (with
an optional second line, a timer since the switch, a picture and a button),
and it updates by itself when you log a switch.

Discord only accepts Rich Presence from apps on the same computer as the
Discord desktop app, so this runs in Prism on **Linux or macOS**, not on
phones. Switches logged on your phone show up once they sync to the
computer.

1. Go to <https://discord.com/developers/applications> › **New
   Application**. The name you give it is what your profile says you're
   "Playing" (for example "Prism" or "Fronting").
2. Copy the **Application ID** (General Information) into Settings ›
   Discord › Application ID in Prism on your computer, and turn on "Show
   who's fronting on Discord".
3. Keep the Discord desktop app open. Prism connects by itself, and
   reconnects if Discord restarts.

The Application ID isn't secret, needs no bot and no password. Builds can
also include one with `--dart-define=PRISM_DISCORD_APP_ID=<id>`, so people
can skip step 1.

Privacy: choose headmates who are never named (they're left out, or the
status says "Someone's fronting"), or show only how many are fronting, or
only your own text. Pictures only show for headmates with a PluralKit
avatar, because Discord can only show pictures that are on the web.

- **Flatpak:** the Prism Flatpak can reach Discord's socket, including the
  Flatpak and Snap builds of Discord and Vesktop.
- **macOS:** the App Sandbox blocks the socket Discord uses. Rich
  Presence works in builds without the sandbox.

## Server widgets: your servers on Home

Shows each server's name, how many are online, who's in voice, and a Join
button. Add servers in Settings › Discord › Server widgets (paste an invite
link or the server ID), then **Add to Home**. Works on every device.

The server needs its widget on: Server Settings › Widget › **Enable Server
Widget** (anyone who manages the server can do it). Discord shares up to
about 100 online people in the widget.

Discord invite links (discord.gg/…) in posts, boards, journal entries and
chat also show as a card with the server and a Join button.
