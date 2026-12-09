<p align="center">
  <img src="docs/icon.png" width="128" alt="Scrobblemaxx app icon: a music note beside sync arrows on a magenta background">
</p>

# Scrobblemaxx

A native **macOS & iOS** app that scrobbles your Apple Music listening to **ListenBrainz** (including self-hosted servers like Maloja or Koito) and/or **Last.fm**.

> this project heavily relied on models from anthropic and google!!!!!!!!!!!

## What it does
- **macOS (menu-bar app):** Real-time Apple Music tracking with blurred album art, interactive progress bar, Liquid Glass controls, offline queue, OOBE setup assistant, and track metadata editing.
- **iOS (iPhone & iPad app):** Compares Apple Music library play counts against a saved baseline (the same reliable approach Last.fm’s iOS app uses) — with a review-before-scrobbling list by default, an optional **Auto-scrobble on scan** toggle, background refresh (`BGAppRefreshTask`), live Now Playing while open, and tag editing.
- **Dual-service scrobbling:** Connect ListenBrainz, a self-hosted ListenBrainz-compatible server (e.g. Maloja), Last.fm, or both at the same time.

## Screenshots

| macOS menu bar | iOS Scan tab |
| --- | --- |
| <img src="docs/screenshots/macos-menu.png" width="360" alt="Scrobblemaxx macOS menu-bar panel showing the now-playing track over blurred album art"> | <img src="docs/screenshots/ios-scan.png" width="240" alt="Scrobblemaxx iOS Scan tab showing All Caught Up after a library scan"> |

## Installing (macOS)
1. Download **Scrobblemaxx-AppleSilicon-Installer.zip** (M-series Macs) or **Scrobblemaxx-Intel-Installer.zip** (Intel Macs) from the [latest release](https://github.com/jun0p3r/scrobblemaxx/releases/latest).
2. Unzip it and open **Scrobblemaxx-….pkg**.
3. The installer isn't notarized by Apple, so macOS will block it the first time. Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to the Scrobblemaxx message.
4. Follow the installer. Scrobblemaxx is installed to Applications and opens in the menu bar when it finishes.

## Building & Running

### Option 1: Open in Xcode (macOS + iOS)
Open `Scrobblemaxx.xcodeproj` in Xcode and choose either scheme:
- **`Scrobblemaxx iOS`** — run on an iOS Simulator or your iPhone/iPad (select your Signing Team in Signing & Capabilities for physical devices).
- **`Scrobblemaxx macOS`** — run the macOS menu-bar app directly.

### Option 2: Build the macOS `.app` from Terminal
```bash
./build.sh
open build/Scrobblemaxx.app
```

To build the branded installer package instead (`build/Scrobblemaxx-AppleSilicon.pkg` or `-Intel.pkg`):
```bash
./package.sh            # or: ./package.sh x86_64
```

### Run Core Unit Tests
```bash
swift test
```

## Setup
On first launch (macOS or iOS), the **Setup Assistant** walks you through:
1. **ListenBrainz (free, recommended):** Paste your User Token from https://listenbrainz.org/settings/ (and optionally a custom Server URL such as `https://your-host/apis/listenbrainz` for Maloja).
2. **Last.fm (optional):** Enter an existing Last.fm API key & shared secret (new keys require Last.fm Pro; existing keys continue to scrobble for free), approve in your browser, and finish login.
3. **Apple Music access:**
   - **macOS:** Allow Automation access to Music for exact playback time and artwork.
   - **iOS:** Allow Media & Apple Music access to record your starting play-count baseline (existing library history won’t be flood-scrobbled).

## Tips
- **Using both Mac and iPhone:** Because iCloud Music Library syncs play counts across devices, keep **Auto-scrobble on scan** off on iOS if you also run Scrobblemaxx on your Mac so you can uncheck Mac-scrobbled plays in the Scan tab before submitting.
- **Short tracks:** There's no 30-second minimum — interludes and skits are scrobbled like any other track (on macOS, once they pass your scrobble point).
- **Fixing a scrobble:** Edit a pending track before it’s sent, or edit a sent scrobble in History to resend it with the original timestamp and save an automatic correction rule for future plays.
- **Hackintosh users (macOS):** If the "control Music" Automation prompt never appears, run `tools/grant-music-access.sh` once (Terminal needs Full Disk Access first).
