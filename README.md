<p align="center">
  <img src="docs/branding/icon-512.png" width="160" alt="Scrobblemaxx app icon: a music note beside sync arrows on a maroon squircle">
</p>

<h1 align="center">Scrobblemaxx</h1>

<p align="center">
  A native <b>macOS &amp; iOS</b> app that scrobbles your Apple Music listening to <b>ListenBrainz</b> (including self-hosted servers like Maloja or Koito) and/or <b>Last.fm</b>, and lets you browse your listens, stats, playlists, and more from ListenBrainz.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-800040?logo=apple&logoColor=white" alt="macOS 13+">
  <img src="https://img.shields.io/badge/iOS-26.6%2B-800040?logo=apple&logoColor=white" alt="iOS 26.6+">
  <img src="https://img.shields.io/badge/Swift-5.9-800040?logo=swift&logoColor=white" alt="Swift 5.9">
</p>

> this project heavily relied on models from anthropic and google!!!!!!!!!!!

## What it does
- **macOS (menu-bar app):** Real-time Apple Music tracking with blurred album art, interactive progress bar, Liquid Glass controls, offline queue, OOBE setup assistant, and track metadata editing.
- **iOS (iPhone & iPad app):** Compares Apple Music library play counts against a saved baseline (the same reliable approach Last.fm’s iOS app uses) — with a review-before-scrobbling list by default, an optional **Auto-scrobble on scan** toggle, background refresh (`BGAppRefreshTask`), live Now Playing while open, and tag editing.
- **Dual-service scrobbling:** Connect ListenBrainz, a self-hosted ListenBrainz-compatible server (e.g. Maloja), Last.fm, or both at the same time.
- **Listens browser:** See everything you've scrobbled, search it, and love, hate, or add listens by hand. On the Mac it's a window with a sidebar (open it from the menu-bar panel, or click Scrobblemaxx in the Dock or Finder); on iOS it's the **Listens** and **Browse** tabs.

## Browsing ListenBrainz
With a ListenBrainz account connected, the browser shows your data straight from ListenBrainz:

| Section | Pages |
| --- | --- |
| **My Dashboard** | **Listens** (table or artwork view, filters, sorting, search, love/hate) · **Stats** (listening-activity chart and top artists, tracks, and albums for any range from this week to all time) · **Taste** (loved and hated tracks) · **Playlists** and **Created for You** (with track lists) |
| **Feed** | **Activity** (listens, loves, follows, and recommendations from you and the people you follow) · **Following** · **Followers** |
| **Explore** | **Fresh Releases** · **Year in Music** · **Huesound** (find album covers by color) · **Link Listens** (recent listens not yet matched to MusicBrainz) · **Similar Users** · **Music Neighborhood** (artists similar to your favorites) · **Cover Art Collage** (3×3 to 5×5 grid of your top albums) |

Pages keep what they've loaded for ten minutes; press **Reload** (⌘R on the Mac, or pull to refresh on iOS) for fresh data. ListenBrainz recalculates stats about once a day. These pages use ListenBrainz.org's own APIs, so self-hosted servers such as Maloja may not support them.

## Screenshots

<details open>
<summary><b>macOS</b></summary>
<br>

| Menu bar | Listens browser |
| --- | --- |
| <img src="docs/screenshots/macos-menu.png" width="360" alt="Scrobblemaxx macOS menu-bar panel showing the now-playing track over blurred album art"> | <img src="docs/screenshots/macos-listens.png" width="480" alt="Listens browser window with the sidebar and a table of listens, showing the Love, Hate, Copy, and Search in Apple Music menu"> |

| Stats | Cover Art Collage | Created for You |
| --- | --- | --- |
| <img src="docs/screenshots/macos-stats.png" width="320" alt="Stats page with a listening-activity chart, top artists, and top tracks for this month"> | <img src="docs/screenshots/macos-cover-art-collage.png" width="320" alt="Cover Art Collage page showing a 5 by 5 grid of top album covers"> | <img src="docs/screenshots/macos-created-for-you.png" width="320" alt="Weekly Exploration playlist from Created for You, with its description and track list"> |

</details>

<details>
<summary><b>iOS</b></summary>
<br>

| Scan | Listens | Browse | Stats |
| --- | --- | --- | --- |
| <img src="docs/screenshots/ios-scan.png" width="200" alt="iOS Scan tab showing All Caught Up after a library scan"> | <img src="docs/screenshots/ios-listens.png" width="200" alt="iOS Listens tab with album artwork, titles, and how long ago each was played"> | <img src="docs/screenshots/ios-browse.png" width="200" alt="iOS Browse tab listing Dashboard, Feed, and Explore pages"> | <img src="docs/screenshots/ios-stats.png" width="200" alt="iOS Stats page with this week's listening activity and top artists"> |

</details>

## Installing (macOS)
Download the latest **`Scrobblemaxx-<version>.pkg`** from [Releases](../../releases) and open it to install into Applications (universal: Apple Silicon and Intel). The installer is unsigned, so if macOS blocks it, right-click the `.pkg` and choose **Open**.

## Building & Running

### Option 1: Open in Xcode (macOS + iOS)
Open `Scrobblemaxx.xcodeproj` in Xcode and choose either scheme:
- **`Scrobblemaxx iOS`** — run on an iOS Simulator or your iPhone/iPad (select your Signing Team in Signing & Capabilities for physical devices).
- **`Scrobblemaxx macOS`** — run the macOS menu-bar app directly.

### Option 2: Build the macOS app or installer from Terminal
Requires Xcode 26 or later (for the Icon Composer app icon and Liquid Glass).
```bash
scripts/build.sh        # universal build/Scrobblemaxx.app
open build/Scrobblemaxx.app

scripts/package.sh      # build/Scrobblemaxx-<version>.pkg
```

### Publishing a Release
Push a new version tag and GitHub Actions builds the `.pkg` and attaches it to a new GitHub Release. The tag sets the app version (`v1.1` → 1.1) and the workflow run number sets the build number. Pushes to `main` without a tag only upload the `.pkg` as a workflow artifact.
```bash
git tag v1.1 && git push origin v1.1
```

### Run Core Unit Tests
```bash
swift test --package-path ScrobblemaxxCore
```

## Project Layout
| Path | Contents |
| --- | --- |
| `Scrobblemaxx.xcodeproj` | Xcode project with the `Scrobblemaxx macOS` and `Scrobblemaxx iOS` schemes |
| `ScrobblemaxxCore/` | Swift package shared by both apps (API clients, persistence, play-count diffing) and its unit tests |
| `macOS/` | Menu-bar app sources, the Listens browser window (`Listens/`), and `Info.plist` |
| `iOS/` | iPhone & iPad app sources, the Listens and Browse tabs (`Listens/`, `Browse/`), and `Info.plist` |
| `Shared/` | App icon (`AppIcon.icon`), asset catalog, and the ListenBrainz browser pages (`ListenBrainzPages/`) used by both apps |
| `scripts/` | Build, packaging, and Hackintosh helper scripts |
| `docs/` | README screenshots and branding renders |

## Setup
On first launch (macOS or iOS), the **Setup Assistant** walks you through:
1. **ListenBrainz (free, recommended):** Paste your User Token from https://listenbrainz.org/settings/ (and optionally a custom Server URL such as `https://your-host/apis/listenbrainz` for Maloja).
2. **Last.fm (optional):** Enter an existing Last.fm API key & shared secret (new keys require Last.fm Pro; existing keys continue to scrobble for free), approve in your browser, and finish login.
3. **Apple Music access:**
   - **macOS:** Allow Automation access to Music for exact playback time and artwork.
   - **iOS:** Allow Media & Apple Music access to record your starting play-count baseline (existing library history won’t be flood-scrobbled).

## Branding
- **App icon:** `Shared/AppIcon.icon` (Icon Composer). Xcode generates the Liquid Glass icon plus fallback images for older macOS and iOS versions. Exported renders are in `docs/branding/`.
- **Accent color:** Maroon, the macOS color picker crayon (`#800040`), from `AccentColor` in `Shared/Assets.xcassets`. It is set as the global accent color for both apps.

## Tips
- **Using both Mac and iPhone:** Because iCloud Music Library syncs play counts across devices, keep **Auto-scrobble on scan** off on iOS if you also run Scrobblemaxx on your Mac so you can uncheck Mac-scrobbled plays in the Scan tab before submitting.
- **Short tracks:** There's no 30-second minimum — interludes and skits are scrobbled like any other track (on macOS, once they pass your scrobble point).
- **Opening the browser quickly (macOS):** Click the browser button next to the options arrow in the menu-bar panel, choose **Browse Listens…** in the options, or click Scrobblemaxx's icon in the Dock or Finder while it's running.
- **Fixing a scrobble:** Edit a pending track before it’s sent, or edit a sent scrobble in History to resend it with the original timestamp and save an automatic correction rule for future plays.
- **Hackintosh users (macOS):** If the "control Music" Automation prompt never appears, run `scripts/grant-music-access.sh` once (Terminal needs Full Disk Access first).
