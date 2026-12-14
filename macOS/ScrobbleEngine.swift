import AppKit
import Foundation
import ScrobblemaxxCore

// MARK: - PlaybackClock

/// Current playback position, published separately from `ScrobbleEngine` (see `clock`).
@MainActor
final class PlaybackClock: ObservableObject {
    @Published private(set) var position: TimeInterval = 0

    /// Publishes only real changes, so a paused track doesn't trigger redraws every tick.
    func update(_ newValue: TimeInterval) {
        if newValue != position { position = newValue }
    }
}

// MARK: - ScrobbleEngine

/// macOS live playback engine: observes Apple Music via `MusicObserver` + `MusicBridge`,
/// tracks elapsed playback against the user's scrobble threshold, loads album artwork/avatars,
/// and delegates auth, queueing, history, corrections, and network delivery to `ScrobbleCoordinator`.
@MainActor
final class ScrobbleEngine: ObservableObject {
    let coordinator = ScrobbleCoordinator()

    // macOS scrobbling settings
    @Published var enabled: Bool = UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "enabled") }
    }
    /// Fraction of the track that must be played before scrobbling (standard guideline is ≥ 50%).
    @Published var scrobblePercent: Double = UserDefaults.standard.object(forKey: "scrobblePercent") as? Double ?? 0.5 {
        didSet { UserDefaults.standard.set(scrobblePercent, forKey: "scrobblePercent") }
    }
    /// Also scrobble after 4 minutes of play, whichever comes first (standard rule).
    @Published var capAtFourMinutes: Bool = UserDefaults.standard.object(forKey: "capAtFourMinutes") as? Bool ?? true {
        didSet { UserDefaults.standard.set(capAtFourMinutes, forKey: "capAtFourMinutes") }
    }

    // Playback state
    @Published private(set) var currentTrack: Track?
    @Published private(set) var playerState: PlayerState = .stopped
    /// Playback position lives in its own object so the twice-a-second update only redraws
    /// the progress bar instead of every view (and the menu-bar scene) observing the engine.
    let clock = PlaybackClock()
    var position: TimeInterval { clock.position }
    @Published private(set) var artwork: NSImage? {
        didSet { artworkLuminance = artwork.map(ArtworkProvider.luminance(of:)) ?? 0 }
    }
    @Published private(set) var artworkLuminance: Double = 0
    @Published private(set) var currentScrobbled = false

    // macOS-specific UI state
    @Published private(set) var avatar: NSImage?
    /// Whether we may ask Music for position/artwork. When denied, position is only an estimate.
    @Published private(set) var musicAccess: MusicBridge.Access = .notDetermined

    // Forwarded coordinator state
    var credentials: Credentials { coordinator.credentials }
    var pendingToken: String? { coordinator.pendingToken }
    var hasCompletedOnboarding: Bool { coordinator.hasCompletedOnboarding }
    var history: [HistoryItem] { coordinator.history }
    var queue: [QueuedScrobble] { coordinator.queue }
    var status: String { coordinator.status }
    var lastfmStatus: String { coordinator.lastfmStatus }
    var listenBrainzStatus: String { coordinator.listenBrainzStatus }
    var client: LastfmClient? { coordinator.lastfmClient }
    var listenBrainzClient: ListenBrainzClient? { coordinator.listenBrainzClient }
    var listenBrainzServerDisplayName: String { coordinator.listenBrainzServerDisplayName }
    var lastfmProfileURL: URL? { coordinator.lastfmProfileURL }
    var listenBrainzProfileURL: URL? { coordinator.listenBrainzProfileURL }
    var profileURL: URL? { coordinator.profileURL }

    private let observer = MusicObserver()
    private let bridge = MusicBridge()
    private var originalTrack: Track?
    private var currentOverride: Track?
    private var currentHistoryID: UUID?

    private var playStartedAt: Date?
    private var accumulated: TimeInterval = 0
    private var trackStartTimestamp = 0
    private var positionAnchor: (value: TimeInterval, at: Date)?
    private var lastPositionSync = Date.distantPast
    private var positionInFlight = false
    private var timers: [Timer] = []
    private var avatarInFlight = false
    private var lastfmAvatarUnavailable = false

    private var dockBadgeCount = 0

    /// Shows the number of waiting scrobbles on the Dock icon (visible while the Listens
    /// window is open), and clears it once everything is sent.
    private func updateDockBadge() {
        let count = coordinator.queue.count
        guard count != dockBadgeCount else { return }
        dockBadgeCount = count
        NSApp.dockTile.badgeLabel = count > 0 ? count.formatted() : nil
    }

    init() {
        coordinator.onStateChanged = { [weak self] in
            self?.objectWillChange.send()
            self?.updateDockBadge()
        }
        coordinator.onLastfmCredentialsChanged = { [weak self] in
            guard let self else { return }
            self.lastfmAvatarUnavailable = false
            if self.credentials.username == nil { self.avatar = nil }
            ArtworkProvider.shared.resetLastfmAvailability()
        }

        observer.onChange = { [weak self] track, state in
            Task { @MainActor in self?.handle(track: track, state: state) }
        }
        observer.start()

        Task {
            // Defer the system Automation prompt until the user reaches the permission step in OOBE.
            await refreshMusicAccess(ask: hasCompletedOnboarding)
            if let snap = await bridge.snapshot(), originalTrack == nil {
                handle(track: snap.track, state: snap.state, alreadyPlayed: snap.position)
            }
        }

        timers = [
            Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.tick() }
            },
            Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
                Task { @MainActor in await self?.coordinator.flushQueue() }
            },
        ]
        updateDockBadge()
        Task { await coordinator.flushQueue() }
        loadAvatar()
    }

    func panelOpened() {
        if avatar == nil && !lastfmAvatarUnavailable { loadAvatar() }
        if musicAccess != .granted { Task { await refreshMusicAccess(ask: false) } }
    }

    func completeOnboarding() {
        coordinator.completeOnboarding()
    }

    func refreshMusicAccess(ask: Bool) async {
        let access = await bridge.checkAccess(ask: ask)
        let gained = access == .granted && musicAccess != .granted
        musicAccess = access
        if gained, let t = currentTrack {
            syncPosition()
            if artwork == nil { loadArtwork(for: t) }
        }
    }

    private func loadAvatar() {
        guard !lastfmAvatarUnavailable, let client, let user = credentials.username else {
            if credentials.username == nil { avatar = nil }
            return
        }
        guard !avatarInFlight else { return }
        avatarInFlight = true
        Task {
            defer { avatarInFlight = false }
            do {
                guard let url = try await client.userImageURL(user: user),
                      let (data, _) = try? await URLSession.shared.data(from: url) else { return }
                avatar = NSImage(data: data)
            } catch let error as LastfmError where error.isProRequired {
                lastfmAvatarUnavailable = true
            } catch {
                // Transient error; panelOpened() can retry later.
            }
        }
    }

    // MARK: - Playback tracking

    private func sameTrack(_ a: Track?, _ b: Track?) -> Bool {
        guard let a, let b else { return false }
        if let pa = a.persistentID, let pb = b.persistentID { return pa == pb }
        return a.artist == b.artist && a.title == b.title
    }

    private func handle(track raw: Track?, state: PlayerState, alreadyPlayed: TimeInterval = 0) {
        let isNew = !sameTrack(raw, originalTrack)
        if isNew {
            accumulated = alreadyPlayed
            playStartedAt = nil
            currentScrobbled = false
            currentOverride = nil
            currentHistoryID = nil
            positionAnchor = (alreadyPlayed, Date())
            clock.update(alreadyPlayed)
            artwork = nil
            trackStartTimestamp = Int(Date().timeIntervalSince1970 - alreadyPlayed)
        }
        originalTrack = raw
        currentTrack = currentOverride ?? raw.map(coordinator.corrected)

        let wasPlaying = playStartedAt != nil
        playerState = raw == nil ? .stopped : state

        if playerState == .playing {
            if !wasPlaying {
                playStartedAt = Date()
                if enabled, let t = currentTrack { coordinator.sendNowPlaying(t) }
            }
        } else if let start = playStartedAt {
            accumulated += Date().timeIntervalSince(start)
            playStartedAt = nil
        }

        if isNew, let t = currentTrack {
            if musicAccess == .notDetermined || musicAccess == .musicNotRunning {
                Task { await refreshMusicAccess(ask: true) }
            }
            loadArtwork(for: t)
        }
        syncPosition()
        tick()
    }

    private func loadArtwork(for track: Track) {
        if let img = ArtworkProvider.shared.memoryCached(for: track, size: .panel) {
            artwork = img
            return
        }
        let targetKey = ArtworkProvider.key(for: track)
        Task {
            if let disk = await ArtworkProvider.shared.cached(for: track, size: .panel) {
                if currentTrack.map(ArtworkProvider.key(for:)) == targetKey { artwork = disk }
                return
            }
            let data = await bridge.currentArtworkData()
            let img = await ArtworkProvider.shared.fetch(for: track, musicData: data, client: client, size: .panel)
            if currentTrack.map(ArtworkProvider.key(for:)) == targetKey { artwork = img }
        }
    }

    private func playedTime() -> TimeInterval {
        accumulated + (playStartedAt.map { Date().timeIntervalSince($0) } ?? 0)
    }

    private func syncPosition() {
        guard !positionInFlight, currentTrack != nil else { return }
        positionInFlight = true
        lastPositionSync = Date()
        Task {
            let p = await bridge.playerPosition()
            positionInFlight = false
            positionAnchor = (p ?? playedTime(), Date())
            updatePosition()
        }
    }

    private func updatePosition() {
        guard let anchor = positionAnchor else { clock.update(0); return }
        let drift = playerState == .playing ? Date().timeIntervalSince(anchor.at) : 0
        let duration = currentTrack?.duration ?? 0
        clock.update(duration > 0 ? min(anchor.value + drift, duration) : anchor.value + drift)
    }

    func threshold(for track: Track) -> TimeInterval? {
        guard track.duration > 0 else { return nil }
        let point = track.duration * min(max(scrobblePercent, 0), 1)
        return capAtFourMinutes ? min(point, 240) : point
    }

    var thresholdFraction: Double? {
        guard let t = currentTrack, let th = threshold(for: t) else { return nil }
        return th / t.duration
    }

    private func tick() {
        if playerState == .playing, Date().timeIntervalSince(lastPositionSync) > 5 { syncPosition() }
        updatePosition()

        guard let track = currentTrack, let threshold = threshold(for: track),
              playedTime() >= threshold, !currentScrobbled
        else { return }
        currentScrobbled = true
        guard enabled, let raw = originalTrack else { return }

        let item = coordinator.enqueueScrobble(
            original: raw,
            scrobble: Scrobble(track: track, timestamp: trackStartTimestamp)
        )
        currentHistoryID = item.id
    }

    // MARK: - Editing

    func editable(_ target: EditTarget) -> (track: Track, alreadySent: Bool)? {
        switch resolve(target) {
        case .current:
            return currentTrack.map { ($0, false) }
        case .history(let id):
            guard let item = history.first(where: { $0.id == id }) else { return nil }
            return (item.scrobble.track, [.sent, .resent].contains(item.status))
        }
    }

    private func resolve(_ target: EditTarget) -> EditTarget {
        if target == .current, currentScrobbled, let id = currentHistoryID { return .history(id) }
        return target
    }

    func applyEdit(_ target: EditTarget, artist: String, title: String, album: String, albumArtist: String, remember: Bool) {
        func apply(to t: Track) -> Track {
            var t = t
            t.artist = artist.trimmingCharacters(in: .whitespaces)
            t.title = title.trimmingCharacters(in: .whitespaces)
            t.album = album.trimmingCharacters(in: .whitespaces)
            t.albumArtist = albumArtist.trimmingCharacters(in: .whitespaces)
            return t
        }

        if target == .current, let t = currentTrack {
            currentOverride = apply(to: t)
            currentTrack = currentOverride
        }

        switch resolve(target) {
        case .current:
            if remember, let raw = originalTrack, let fixed = currentTrack {
                coordinator.saveCorrection(for: raw, corrected: fixed)
            }
            if enabled, playerState == .playing, let t = currentTrack {
                coordinator.sendNowPlaying(t)
            }
        case .history(let id):
            Task {
                let urls = await coordinator.editHistoryItem(
                    id: id,
                    artist: artist,
                    title: title,
                    album: album,
                    albumArtist: albumArtist,
                    remember: remember
                )
                for url in urls { NSWorkspace.shared.open(url) }
            }
        }
    }

    // MARK: - Auth delegation

    func saveAPIKeys(key: String, secret: String) {
        coordinator.saveAPIKeys(key: key, secret: secret)
    }

    func beginLogin() async {
        if let url = await coordinator.beginLastfmLogin() {
            NSWorkspace.shared.open(url)
        }
    }

    func cancelLogin() {
        coordinator.cancelLastfmLogin()
    }

    func finishLogin() async {
        if await coordinator.finishLastfmLogin() {
            loadAvatar()
        }
    }

    func logout() {
        coordinator.logoutLastfm()
    }

    @discardableResult
    func connectListenBrainz(token: String, serverURL: String) async -> Bool {
        await coordinator.connectListenBrainz(token: token, serverURL: serverURL)
    }

    func disconnectListenBrainz() {
        coordinator.disconnectListenBrainz()
    }
}
