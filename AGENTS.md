# AGENTS.md

Guidance for coding agents working on **Scrobblemaxx**, a native **macOS + iOS** app that scrobbles Apple Music playback to ListenBrainz (including compatible self-hosted servers such as Maloja) and/or Last.fm.

## Project Overview

- **Platforms & Toolchain**:
  - **Shared Core (`ScrobblemaxxCore`)**: Pure Swift Package library (`ScrobblemaxxCore/Package.swift`, Swift 5.9+) targeting **macOS 13.0+** and **iOS 16.0+**.
  - **macOS App (`Scrobblemaxx macOS`)**: Menu-bar-only agent app (`LSUIElement = true`) targeting **macOS 13.0+** with progressive enhancement for **macOS 26 Liquid Glass** (`#available(macOS 26, *)`).
  - **iOS App (`Scrobblemaxx iOS`)**: Native iPhone & iPad app targeting **iOS 26.6+** (`IPHONEOS_DEPLOYMENT_TARGET`), so iOS 26 APIs such as Liquid Glass need no availability checks; it uses Apple Music library play-count comparison (`MPMediaQuery`) + `BGAppRefreshTask`.
- **Dependencies**: Zero third-party packages; Apple system frameworks only (`SwiftUI`, `AppKit` / `UIKit`, `Foundation`, `CryptoKit`, `Security`, `ServiceManagement`, `CoreServices`, `MediaPlayer`, `BackgroundTasks`, `os`).

## Build, Test & Verification

- **SwiftPM unit tests** (`ScrobblemaxxCore` Swift Testing suite):
  ```bash
  swift test --package-path ScrobblemaxxCore
  ```
- **Xcode Multiplatform Project (`Scrobblemaxx.xcodeproj`)**:
  - **iOS Simulator**:
    ```bash
    xcodebuild -project Scrobblemaxx.xcodeproj -scheme "Scrobblemaxx iOS" -destination "platform=iOS Simulator,name=iPhone 18 Pro" build
    ```
  - **macOS App**:
    ```bash
    xcodebuild -project Scrobblemaxx.xcodeproj -scheme "Scrobblemaxx macOS" -destination "platform=macOS" build
    ```
- **Release macOS `.app` bundle** (`xcodebuild`, default: universal; optionally pass `arm64` or `x86_64`):
  ```bash
  scripts/build.sh
  open build/Scrobblemaxx.app
  ```
- **Installer package** (unsigned `build/Scrobblemaxx-<version>.pkg` installing to `/Applications`; version defaults to `CFBundleShortVersionString`):
  ```bash
  scripts/package.sh [version]
  ```
- **CI / Releases**: `.github/workflows/build.yml` runs `scripts/package.sh` on `macos-26`; pushing a `v*` tag publishes the `.pkg` as a GitHub Release. The tag (minus `v`) becomes `MARKETING_VERSION` and the run number becomes `CURRENT_PROJECT_VERSION`; both `Info.plist` files read those build settings.
- **Branding**: App icon is `Shared/AppIcon.icon` (Icon Composer); global accent color is `AccentColor` (macOS crayon Maroon `#800040`) in `Shared/Assets.xcassets`.
- **Hackintosh / OCLP TCC helper**: `scripts/grant-music-access.sh` is an opt-in macOS workaround for systems that never display Automation prompts. Do not run it automatically.

## Architecture & Source Map

### Shared Core (`ScrobblemaxxCore/Sources/ScrobblemaxxCore/`)

| File | Responsibility |
| --- | --- |
| `Models.swift` | Shared `Track`, `Scrobble`, `ScrobbleService`, `HistoryItem`, `QueuedScrobble`, `EditTarget`, `PlayCountRecord`, `PlayCountSnapshot`, and `DetectedPlay`. |
| `Keychain.swift` | Single generic-password Keychain item (`com.fr.LastfmScrobbler` / `credentials`) storing Last.fm and ListenBrainz credentials with backward-compatible `Codable` decoding. |
| `ListenBrainzClient.swift` | ListenBrainz API v1 client (`/1/validate-token`, `/1/submit-listens` with `playing_now`, `single`, and batched `import`), supporting official ListenBrainz and custom self-hosted URLs (Maloja, Koito, etc.). |
| `LastfmClient.swift` | Signed Last.fm 2.0 API client (MD5 `api_sig`, browser token/session auth, `track.updateNowPlaying`, batched `track.scrobble` up to 50 tracks, Error 33 Pro detection). |
| `ScrobbleStore.swift` | Shared atomic JSON persistence (`queue.json`, `history.json`, `corrections.json`, `playcount_snapshot.json`) under `Application Support/LastfmScrobbler/`, plus correction key helpers. |
| `PlayCountDiffEngine.swift` | Pure, unit-tested play-count comparison engine for iOS: baseline creation, delta detection (with anomaly capping; no minimum track length), backward timestamp spacing for repeat plays, correction application, and baseline merging. |
| `BootArgs.swift` | Pure parser for `kern.bootargs`: detects OpenCore/Hackintosh AMFI flags (`amfi_get_out_of_my_way`, `amfi` bit `0x80`) that make macOS deny Automation without prompting. |
| `ScrobbleCoordinator.swift` | Shared `@MainActor ObservableObject` managing auth, dual-service submission, offline queueing, history, saved corrections, and onboarding state. |

### macOS Menu-Bar App (`macOS/`)

| File | Responsibility |
| --- | --- |
| `App.swift` | `@main` `ScrobblemaxxApp` (`MenuBarExtra`), `MenuBarIcon`, and `AuxWindow` (`NSWindow` / `NSTabViewController` host for Settings, Edit, and OOBE windows). |
| `ScrobbleEngine.swift` | macOS live playback engine bridging `MusicObserver` + `MusicBridge` + `ArtworkProvider` into `ScrobbleCoordinator`. |
| `MusicObserver.swift` | Listens to `com.apple.Music.playerInfo` via `DistributedNotificationCenter` (no Automation permission needed). |
| `MusicBridge.swift` | Serialized AppleScript bridge (`DispatchQueue`) for playback position, artwork bytes, and initial snapshot. Never launches Music implicitly. |
| `ArtworkProvider.swift` | Artwork lookup (`Music.app` → Last.fm [skips after Error 33] → iTunes Search), SHA-256 disk cache, and luminance calculation. |
| `MenuView.swift` | 340×340 menu-bar panel with optional blurred artwork backdrop, track metadata, progress bar, Liquid Glass floating controls, and expandable `OptionsCard`. |
| `TrackProgressBar.swift` | Full-track progress bar with interactive scrobble-threshold marker and floating capsule tooltip. |
| `SettingsView.swift` | Toolbar-tabbed Settings panes: `GeneralSettingsView`, `AppearanceSettingsView`, and `AccountSettingsView`. |
| `OnboardingView.swift` | First-run macOS OOBE Setup Assistant (Welcome, Accounts, Apple Music Access, Ready). |
| `EditScrobbleView.swift` | Grouped-form dialog for editing current or historical track tags and saving persistent correction rules. |

### iOS App (`iOS/`)

| File | Responsibility |
| --- | --- |
| `ScrobblemaxxIOSApp.swift` | `@main` iOS app, 3-tab `TabView` (Scan, History, Settings), foreground scan trigger, `BGAppRefreshTask` scheduling, and OOBE sheet presentation. |
| `IOSLibraryScanner.swift` | `MPMediaLibrary` authorization, off-main `MPMediaQuery.songs()` snapshot scanning, `PlayCountDiffEngine` diffing, review/auto-scrobble modes, and foreground `MPMusicPlayerController` Now Playing updates. |
| `ScanView.swift` | Main tab: Now Playing card, detected plays review list with checkboxes, swipe-to-edit/discard, pull-to-refresh, and Liquid Glass floating submit bar. |
| `HistoryView.swift` | Recent scrobbles list with status indicators, offline retry, and tap-to-edit/resend. |
| `AccountsSettingsView.swift` | ListenBrainz (token + optional Server URL), Last.fm login, **Auto-scrobble on scan** toggle, baseline reset, and Setup Assistant launcher. |
| `EditScrobbleSheet.swift` | Edit pending detected plays or sent history entries, with optional persistent correction rules. |
| `OnboardingSheet.swift` | First-run iOS OOBE sheet (Welcome, Accounts, Apple Music Library Access + Baseline, Scan Mode). |
| `Info.plist` | Declares `NSAppleMusicUsageDescription`, `UIBackgroundModes` (`fetch`), and `BGTaskSchedulerPermittedIdentifiers`. |

### Unit Tests (`ScrobblemaxxCore/Tests/ScrobblemaxxCoreTests/`)

| File | Responsibility |
| --- | --- |
| `ScrobblemaxxCoreTests.swift` | Swift Testing (`@Test`, `#expect`) suite covering `PlayCountDiffEngine`, `ListenBrainzClient` URL normalization/profile URLs, backward-compatible `Credentials` decoding, and `BootArgs` parsing. |

## Critical Invariants & Constraints

1. **Preserve legacy identifiers and data paths**:
   - Bundle ID is `com.fr.LastfmScrobbler` across `macOS/Info.plist`, `iOS/Info.plist`, `Scrobblemaxx.xcodeproj`, `scripts/build.sh`, `Keychain.swift`, and `MusicBridge.swift`.
   - Persistent files (`queue.json`, `history.json`, `corrections.json`, `playcount_snapshot.json`, `Artwork/`) live under `Application Support/LastfmScrobbler/`.
   - Do **not** rename these identifiers or directories; existing user Keychain items, TCC permissions, history, and corrections depend on them.
2. **Never launch Music.app implicitly on macOS**:
   - Every AppleScript invocation in `MusicBridge` must check `MusicBridge.isMusicRunning` and wrap commands in `if application "Music" is running then ... end if`.
   - Respect declined Automation permission (`-1743` / `errAEEventNotPermitted`) and stop prompting.
3. **Never flood historical scrobbles on iOS first scan**:
   - When `playcount_snapshot.json` does not exist yet, `IOSLibraryScanner` must capture a baseline snapshot without emitting scrobbles.
   - Review-before-scrobbling is the default (`autoScrobbleOnScan == false`) so users who also scrobble on macOS can uncheck iCloud-synced plays before submitting.
4. **Maintain OS compatibility with progressive Liquid Glass**:
   - Minimum targets: macOS app **13.0+**, iOS app **26.6+**, and `ScrobblemaxxCore` macOS 13 / iOS 16 (keep the shared package free of newer APIs).
   - On macOS, gate macOS 14+ and macOS 26 Liquid Glass APIs (`GlassEffectContainer`, `.glassEffect`, `.buttonStyle(.glass)` / `.glassProminent`, `ConcentricRectangle`, `SliderTick`) behind `#available(...)` with clean fallbacks. Code in `Shared/` is built by both apps, so it must compile for macOS 13.
   - CI builds the macOS app with Xcode 26.6: avoid APIs that need the Xcode 27 SDK (for example `alert(_:item:)`), even when the runtime target would allow them.
   - Respect `accessibilityReduceTransparency` and `accessibilityReduceMotion` on both platforms.

## Code Style & Testing

- **Formatting**: 4-space indentation, clear `// MARK: -` sectioning, simple sorted imports at the top of each file.
- **Conventions**: PascalCase for types, camelCase for properties/methods, `@State private var` for SwiftUI state, `let` for constants.
- **Safety**: Avoid force unwrapping (`!`), especially on `URL(string:)` and optionals.
- **Concurrency**: Prefer Swift `async`/`await` and `@MainActor` isolation over Combine pipelines.
- **Testing**: Use Swift's `Testing` framework (`@Suite`, `@Test`, `#expect`) for unit tests and `XCUIAutomation` for UI tests.
