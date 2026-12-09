# AGENTS.md

Guidance for coding agents working on **Scrobblemaxx**, a native macOS menu-bar app that scrobbles Apple Music playback to ListenBrainz (including compatible self-hosted servers) and/or Last.fm.

## Project Overview

- **Platform & Toolchain**: Pure Swift Package (`Package.swift`, Swift 5.9+) targeting **macOS 13.0+** (`LSMinimumSystemVersion` = `13.0`) with progressive enhancement for **macOS 26 Liquid Glass** and modern SwiftUI APIs via `#available(macOS 26, *)`.
- **App Mode**: Menu-bar-only agent app (`LSUIElement = true` in `Info.plist`) with no Dock icon.
- **Dependencies**: Zero third-party packages; uses Apple system frameworks only (`SwiftUI`, `AppKit`, `Foundation`, `CryptoKit`, `Security`, `ServiceManagement`, `CoreServices`, `os`).

## Build, Run & Verification

- **Xcode / MCP**: Prefer `BuildProject` and `XcodeRefreshCodeIssuesInFile` when working from Xcode.
- **Command-line debug build**:
  ```bash
  swift build
  ```
- **Release `.app` bundle** (default: host architecture; optionally pass `arm64` or `x86_64`):
  ```bash
  ./build.sh
  open build/Scrobblemaxx.app
  ```
  `build.sh` compiles the release binary, generates `AppIcon.icns` from `Resources/AppIcon.png`, copies `Info.plist`, and ad-hoc signs the bundle with a bundle-identifier designated requirement (`designated => identifier "com.fr.LastfmScrobbler"`) so macOS Automation and Keychain permissions survive rebuilds.
- **Hackintosh / OCLP TCC helper**: `tools/grant-music-access.sh` is an opt-in user workaround for systems that never display Automation prompts. Do not run it automatically.

## Architecture & Source Map

All Swift sources live in `Sources/Scrobblemaxx/`:

| File | Responsibility |
| --- | --- |
| `App.swift` | `@main` `ScrobblemaxxApp` (`MenuBarExtra` with `.window` style), `MenuBarIcon` (macOS 26 SF Symbols with custom-drawn macOS 13–15 fallbacks), and `AuxWindow` (AppKit `NSWindow` / `NSTabViewController` host for Settings and Edit windows). |
| `ScrobbleEngine.swift` | `@MainActor` `ObservableObject` coordinating playback state, scrobble thresholds, per-service offline queue, history (up to 50 items), saved metadata correction rules, avatar loading, and ListenBrainz / Last.fm authentication. |
| `MusicObserver.swift` | Listens to `com.apple.Music.playerInfo` via `DistributedNotificationCenter` (requires no Automation permission). |
| `MusicBridge.swift` | Serialized AppleScript bridge (`DispatchQueue`) for playback position, album artwork bytes, and initial launch snapshot. |
| `ListenBrainzClient.swift` | ListenBrainz API v1 client (`/1/validate-token`, `/1/submit-listens` with `playing_now`, `single`, and batched `import`), supporting official ListenBrainz and custom self-hosted URLs (Maloja, Koito, etc.). |
| `LastfmClient.swift` | Signed Last.fm 2.0 API client (MD5 `api_sig`, desktop token/session auth, `track.updateNowPlaying`, batched `track.scrobble` up to 50 tracks, user/album artwork lookup, Error 33 Pro detection). |
| `ArtworkProvider.swift` | Artwork lookup pipeline (`Music.app` → Last.fm → iTunes Search, skipping Last.fm after Error 33), in-memory + SHA-256 disk cache, and perceived luminance calculation for adaptive scrims. |
| `Keychain.swift` | Stores all secrets (`apiKey`, `apiSecret`, `sessionKey`, `username`, `listenBrainzToken`, `listenBrainzUsername`, `listenBrainzURL`) in a single generic-password Keychain item so rebuilds prompt at most once. |
| `MenuView.swift` | 340×340 menu-bar panel with optional blurred artwork backdrop, track metadata, progress bar, Liquid Glass floating controls, and expandable `OptionsCard`. |
| `TrackProgressBar.swift` | Full-track progress bar with interactive scrobble-threshold marker and floating capsule tooltip. |
| `SettingsView.swift` | Toolbar-tabbed Settings panes: `GeneralSettingsView`, `AppearanceSettingsView`, and `AccountSettingsView`. |
| `OnboardingView.swift` | First-run OOBE setup assistant (Welcome, Accounts, Apple Music Access, Ready) with Liquid Glass styling on macOS 26+ and macOS 13–15 fallbacks. |
| `EditScrobbleView.swift` | Grouped-form dialog for editing current or historical track tags and saving persistent correction rules. |

## Critical Invariants & Constraints

1. **Preserve legacy identifiers and data paths**:
   - Bundle ID is `com.fr.LastfmScrobbler` (`Info.plist`, `build.sh`, `Keychain.swift`, `MusicBridge.swift` logger).
   - Persistent files (`queue.json`, `history.json`, `corrections.json`, `Artwork/`) live under `~/Library/Application Support/LastfmScrobbler/`.
   - Do **not** rename these identifiers or directories; existing user Keychain items, TCC permissions, history, and corrections depend on them.
2. **Never launch Music.app implicitly**:
   - Every AppleScript invocation in `MusicBridge` must check `MusicBridge.isMusicRunning` and wrap commands in `if application "Music" is running then ... end if`.
   - Respect declined Automation permission (`-1743` / `errAEEventNotPermitted`) and stop prompting.
3. **Keep `AuxWindow` for Settings and Edit windows**:
   - Because this is an `LSUIElement` menu-bar app targeting macOS 13+, AppKit-backed `NSWindow` / `NSTabViewController` windows survive popover dismissal, reliably activate the app, and support deep-linking to a specific `SettingsTab` (e.g. `.account`).
4. **Maintain macOS 13.0 compatibility**:
   - Gate macOS 14+ and macOS 26+ APIs (such as Liquid Glass modifiers, `ConcentricRectangle`, `SliderTick`, and `NSApp.activate()`) behind `#available(...)` checks with clean fallbacks.
   - Keep `Package.swift` and `Info.plist` deployment targets aligned if the minimum macOS version is ever intentionally changed.
5. **Respect Last.fm scrobbling rules**:
   - Tracks of 30 seconds or less are never scrobbled.
   - Because Last.fm's API cannot edit or delete already-sent scrobbles, editing a sent scrobble resends the corrected entry with the original timestamp and opens the user's Last.fm library for that day.

## UI & Apple HIG Guidelines

- **Liquid Glass (macOS 26+)**:
  - Let standard macOS popovers, grouped `Form`s, and toolbar settings windows adopt Liquid Glass natively. Avoid opaque custom popover backgrounds when album artwork is disabled or unavailable.
  - Wrap floating Liquid Glass elements in a `GlassEffectContainer` and coordinate transitions with `@Namespace` / `glassEffectID`.
  - Use `.glassEffect(.regular, ...)` for floating text-bearing surfaces (`OptionsCard`, marker tooltip) and `.glassEffect(.regular.interactive(), ...)` or `.buttonStyle(.glass)` sparingly for primary floating controls. Never layer glass on top of glass.
  - Use concentric corner geometry (`ConcentricRectangle` with `.containerShape(...)` on macOS 26+, matching continuous corner radii on macOS 13–15) and generous edge padding near rounder window/popover corners.
- **Adaptive Appearance & Accessibility**:
  - Force dark color scheme only when rendering text directly over blurred album artwork; otherwise follow the system appearance (Light & Dark Mode).
  - Respect `accessibilityReduceTransparency` (hide blurred artwork backdrop and use solid fallback surfaces) and `accessibilityReduceMotion` (disable spring/slide transitions).
  - Avoid `.thin` / `.ultraLight` / `.light` font weights over artwork or translucent materials.
  - Provide VoiceOver labels/values for icon-only controls, status indicators, and custom progress views, plus standard keyboard shortcuts (`⌘,` for Settings, `Esc` to dismiss overlays/dialogs, Return for default actions).
- **Native Controls First**:
  - Prefer native SwiftUI controls over `NSViewRepresentable` whenever available on the target OS (e.g., native `Slider` with `SliderTick` on macOS 26+, retaining `NSSlider` only as a macOS 13–15 fallback).
  - Use `.formStyle(.grouped)` for Settings panes and metadata edit dialogs, and restore the most recently viewed Settings pane on reopen.

## Code Style & Testing

- **Formatting**: 4-space indentation, clear `// MARK: -` sectioning, simple sorted imports at the top of each file.
- **Conventions**: PascalCase for types, camelCase for properties/methods, `@State private var` for SwiftUI view state, `let` for constants.
- **Safety**: Avoid force unwrapping (`!`), especially on `URL(string:)` and optionals.
- **Concurrency**: Prefer Swift `async`/`await` and `@MainActor` isolation over Combine pipelines. (Note: `ScrobbleEngine` uses `ObservableObject`/`@Published` for macOS 13 compatibility.)
- **Testing**: When adding tests, use Swift's `Testing` framework for unit tests and `XCUIAutomation` for UI tests.
