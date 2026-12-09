# Scrobblemaxx

A small menu-bar app for macOS that scrobbles what you play in Apple Music to ListenBrainz (or a compatible self-hosted server like Maloja) and/or Last.fm.

> this project heavily relied on models from anthropic and google!!!!!!!!!!!

## What it does
- Shows the current song over its album art, with a progress bar. The small line on the bar marks when the song will scrobble, and turns green once it has.
- Scrobbles to ListenBrainz (including self-hosted ListenBrainz-compatible servers such as Maloja) and/or Last.fm automatically, and queues scrobbles to send later if you're offline.
- Lets you fix wrong song info before or after it's scrobbled.
- Lets you choose when a song counts as played, and how the panel looks.

## Setup

**Quick option: download it.** Grab the zip for your Mac from the [Releases page](https://github.com/jun0p3r/scrobblemaxx/releases): *AppleSilicon* for M1/M2/M3/M4 Macs, *Intel* for older Macs. Unzip it and move the app to Applications. The first time you open it, macOS will block it because it isn't from an identified developer. Go to System Settings → Privacy & Security, scroll down, and click **Open Anyway**. Then skip to step 3.

**Or build it yourself:**

**1. Install Apple's developer tools** (only needed once). Open Terminal and run:
```bash
xcode-select --install
```

**2. Download and build the app:**
```bash
git clone https://github.com/jun0p3r/scrobblemaxx.git
cd scrobblemaxx
./build.sh
open build/Scrobblemaxx.app
```
A music-note icon appears in your menu bar. You can drag `build/Scrobblemaxx.app` into your Applications folder if you like.

**3. Connect ListenBrainz (free, recommended) and/or Last.fm:**
1. Click the menu-bar icon, then **Connect Account…** (or click **⌃** → **Settings** → **Accounts**).
2. **ListenBrainz:** grab your **User Token** from https://listenbrainz.org/settings/, paste it in, and click **Connect**. (For a self-hosted server like Maloja, also enter its ListenBrainz API URL in **Server URL**, e.g. `https://your-host/apis/listenbrainz`.)
3. **Last.fm (optional):** paste an existing Last.fm API key and shared secret (note: new Last.fm API keys require Last.fm Pro; existing keys continue to scrobble for free), click **Log In with Last.fm…**, approve access in your browser, and click **Finish Login**.

You can connect either service on its own, or both at the same time.

**4. Play something in Music.** If macOS asks whether Scrobblemaxx can control Music, click **Allow**. This lets the app show the right playback time and album art.

That's it. To start the app automatically, turn on **Open at login** in Settings → General.

## Tips
- **Fixing a scrobble:** click **⌃**, then *Edit Current Track* or one of your recent scrobbles. For tracks that were already sent, Scrobblemaxx sends a corrected scrobble with the original timestamp and opens your listening history so you can delete the old entry.
- **The time looks wrong, or says "estimated":** the app isn't allowed to control Music. Turn it on in System Settings → Privacy & Security → Automation.
- **Hackintosh users:** if the "control Music" popup never appears, run `tools/grant-music-access.sh` once. Your Terminal needs Full Disk Access first.
