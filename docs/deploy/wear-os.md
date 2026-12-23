# Prism on Wear OS

The watch companion shows who's fronting, lets you log a switch from your
wrist, adds a "Who's fronting" watch-face complication, and can give gentle
check-in buzzes (every 2, 3 or 4 hours, 9am–9pm).

It needs Prism on the paired Android phone. The watch app and the phone app
must come from the same build run (they're signed with the same key, which
is what lets them talk to each other).

## Install

Each Android build run has two APKs in its artifacts and release:

- `Prism-<version>-<sha>.apk`: the phone app.
- `Prism-Watch-<version>-<sha>.apk`: the watch app (Wear OS 3 or newer).

Wear OS has no file manager to install APKs from, so install the watch app
from a computer, or with a phone app that installs APKs onto a watch:

1. On the watch: Settings › System › About › tap **Build number** seven
   times to turn on developer options. Then Settings › Developer options:
   turn on **ADB debugging** and **Debug over Wi-Fi** (note the address
   it shows, like `192.168.1.20:5555`). Newer watches use **Wireless
   debugging** and a pairing code instead.
2. On the computer (with Android platform tools installed):

   ```bash
   adb connect 192.168.1.20:5555
   ```

   ```bash
   adb -s 192.168.1.20:5555 install Prism-Watch-<version>-<sha>.apk
   ```

3. Open Prism on the phone once, so it sends who's fronting to the watch.

## Use

- Open **Prism** on the watch: who's fronting is at the top; tap a name to
  log them as fronting (it's logged on the phone, with the time you tapped,
  even if Prism on the phone is closed).
- Long-press the watch face › edit › complications › **Prism: Who's
  fronting**.
- **Gentle check-ins** at the bottom of the watch app: tap to cycle off /
  every 2 h / 3 h / 4 h.
- Prism's reminders and notifications from the phone already appear on the
  watch the usual way.
