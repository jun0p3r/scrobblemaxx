#if os(iOS)
import Foundation
import MediaPlayer
import ScrobblemaxxCore
import UIKit

/// iOS Apple Music scrobble scanner using `MPMediaQuery` play-count diffing
/// (the same reliable mechanism used by last.fm).
@MainActor
final class IOSLibraryScanner: ObservableObject {
    static let backgroundTaskIdentifier = "com.fr.LastfmScrobbler.library-scan"

    let coordinator = ScrobbleCoordinator()

    // Preferences
    @Published var autoScrobbleOnScan: Bool = UserDefaults.standard.bool(forKey: "iosAutoScrobbleOnScan") {
        didSet { UserDefaults.standard.set(autoScrobbleOnScan, forKey: "iosAutoScrobbleOnScan") }
    }
    /// Remind to scan after a few days without one. Off by default; turning it on asks for
    /// notification permission (see `setScanReminders`).
    @Published private(set) var scanRemindersEnabled: Bool = UserDefaults.standard.bool(forKey: "iosScanReminders") {
        didSet { UserDefaults.standard.set(scanRemindersEnabled, forKey: "iosScanReminders") }
    }
    @Published var scanOnForeground: Bool = UserDefaults.standard.object(forKey: "iosScanOnForeground") as? Bool ?? true {
        didSet { UserDefaults.standard.set(scanOnForeground, forKey: "iosScanOnForeground") }
    }

    // State
    @Published private(set) var authorizationStatus: MPMediaLibraryAuthorizationStatus = MPMediaLibrary.authorizationStatus()
    @Published var pendingPlays: [DetectedPlay] = []
    @Published private(set) var artworkByPersistentID: [String: UIImage] = [:]
    @Published private(set) var nowPlayingTrack: Track?
    @Published private(set) var nowPlayingArtwork: UIImage?
    @Published private(set) var isScanning = false
    @Published private(set) var isSubmitting = false
    @Published private(set) var lastScanDate: Date? {
        didSet {
            if scanRemindersEnabled, let lastScanDate { ScanReminder.schedule(after: lastScanDate) }
        }
    }
    @Published private(set) var hasBaseline: Bool
    @Published private(set) var scanMessage: String = ""

    private var snapshot: PlayCountSnapshot?
    private var latestScannedEntries: [LibrarySongEntry] = []
    private var lastSentNowPlayingID: String?

    var selectedCount: Int {
        pendingPlays.filter(\.isSelected).count
    }

    init() {
        let saved = coordinator.store.load(PlayCountSnapshot.self, filename: ScrobbleStore.snapshotFile)
        self.snapshot = saved
        self.hasBaseline = saved != nil
        self.lastScanDate = saved?.capturedAt

        coordinator.onStateChanged = { [weak self] in
            self?.objectWillChange.send()
        }

        Task {
            await coordinator.flushQueue()
        }
        refreshNowPlaying()
    }

    /// Turns scan reminders on (after asking for notification permission) or off. Returns
    /// `false` when turning on failed because notifications aren't allowed.
    @discardableResult
    func setScanReminders(_ enabled: Bool) async -> Bool {
        guard enabled else {
            scanRemindersEnabled = false
            ScanReminder.cancel()
            return true
        }
        guard await ScanReminder.requestPermission() else {
            scanRemindersEnabled = false
            return false
        }
        scanRemindersEnabled = true
        ScanReminder.schedule(after: lastScanDate ?? .now)
        return true
    }

    // MARK: - Media Library Authorization

    @discardableResult
    func requestAuthorization() async -> MPMediaLibraryAuthorizationStatus {
        let status = await MPMediaLibrary.requestAuthorization()
        authorizationStatus = status
        if status == .authorized && snapshot == nil {
            await scanLibrary(allowAutoSubmit: false)
        }
        return status
    }

    // MARK: - Play-Count Scanning

    /// Reads the local Apple Music library and compares play counts against the stored baseline.
    /// On first run, captures a baseline snapshot without flooding historical scrobbles.
    func scanLibrary(allowAutoSubmit: Bool = true) async {
        guard !isScanning else { return }
        authorizationStatus = MPMediaLibrary.authorizationStatus()

        if authorizationStatus == .notDetermined {
            let status = await MPMediaLibrary.requestAuthorization()
            authorizationStatus = status
        }
        guard authorizationStatus == .authorized else {
            scanMessage = "Allow Apple Music library access in Settings to scan play counts."
            return
        }

        isScanning = true
        defer { isScanning = false }

        let (entries, thumbs) = await Self.readMediaLibrary()
        latestScannedEntries = entries

        let now = Date()
        lastScanDate = now

        guard let previous = snapshot else {
            let initial = PlayCountDiffEngine.makeSnapshot(from: entries, now: now)
            saveSnapshot(initial)
            pendingPlays = []
            scanMessage = entries.isEmpty
                ? "Baseline ready. Add songs to your Apple Music library to scan plays."
                : "Baseline saved for \(entries.count) library songs. Play music, then scan again."
            return
        }

        let detected = PlayCountDiffEngine.diff(
            previous: previous,
            current: entries,
            corrections: coordinator.corrections,
            now: now
        )

        // Cache thumbnails for detected tracks.
        for play in detected {
            if let img = thumbs[play.persistentID] {
                artworkByPersistentID[play.persistentID] = img
            }
        }

        if detected.isEmpty {
            let updated = PlayCountDiffEngine.mergeBaseline(previous, with: entries, now: now)
            saveSnapshot(updated)
            pendingPlays = []
            scanMessage = "Up to date — no new plays found."
            await coordinator.flushQueue()
            return
        }

        if allowAutoSubmit && autoScrobbleOnScan && coordinator.credentials.isLoggedIn {
            let batch = detected.map { (original: $0.original, scrobble: $0.scrobble) }
            _ = await coordinator.enqueueBatch(batch)
            let updated = PlayCountDiffEngine.mergeBaseline(previous, with: entries, now: now)
            saveSnapshot(updated)
            pendingPlays = []
            scanMessage = "Scrobbled \(detected.count) \(detected.count == 1 ? "play" : "plays")."
        } else {
            pendingPlays = detected
            scanMessage = "Found \(detected.count) new \(detected.count == 1 ? "play" : "plays") to review."
        }
    }

    // MARK: - Review & Submit

    func toggleSelection(for id: UUID) {
        guard let i = pendingPlays.firstIndex(where: { $0.id == id }) else { return }
        pendingPlays[i].isSelected.toggle()
    }

    func setAllSelected(_ selected: Bool) {
        for i in pendingPlays.indices {
            pendingPlays[i].isSelected = selected
        }
    }

    func updatePendingPlay(
        id: UUID,
        artist: String,
        title: String,
        album: String,
        albumArtist: String,
        remember: Bool
    ) {
        guard let i = pendingPlays.firstIndex(where: { $0.id == id }) else { return }
        var fixed = pendingPlays[i].scrobble.track
        fixed.artist = artist.trimmingCharacters(in: .whitespaces)
        fixed.title = title.trimmingCharacters(in: .whitespaces)
        fixed.album = album.trimmingCharacters(in: .whitespaces)
        fixed.albumArtist = albumArtist.trimmingCharacters(in: .whitespaces)
        pendingPlays[i].scrobble.track = fixed

        if remember {
            coordinator.saveCorrection(for: pendingPlays[i].original, corrected: fixed)
        }
    }

    func submitSelectedPlays() async {
        guard !isSubmitting, !pendingPlays.isEmpty else { return }
        isSubmitting = true
        defer { isSubmitting = false }

        let chosen = pendingPlays.filter(\.isSelected)
        if !chosen.isEmpty {
            let batch = chosen.map { (original: $0.original, scrobble: $0.scrobble) }
            _ = await coordinator.enqueueBatch(batch)
        }

        commitPendingToBaseline(pendingPlays)
        let submittedCount = chosen.count
        let skippedCount = pendingPlays.count - submittedCount
        pendingPlays = []

        if submittedCount > 0 && skippedCount > 0 {
            scanMessage = "Scrobbled \(submittedCount), skipped \(skippedCount)."
        } else if submittedCount > 0 {
            scanMessage = "Scrobbled \(submittedCount) \(submittedCount == 1 ? "play" : "plays")."
        } else {
            scanMessage = "Skipped \(skippedCount) \(skippedCount == 1 ? "play" : "plays")."
        }
    }

    func discardPlay(_ id: UUID) {
        guard let i = pendingPlays.firstIndex(where: { $0.id == id }) else { return }
        let removed = pendingPlays.remove(at: i)
        // Only commit the track's observed play count once no other pending repeats remain for it.
        if !pendingPlays.contains(where: { $0.persistentID == removed.persistentID }) {
            commitPendingToBaseline([removed])
        }
    }

    func discardAllPending() {
        guard !pendingPlays.isEmpty else { return }
        commitPendingToBaseline(pendingPlays)
        pendingPlays = []
        scanMessage = "Cleared pending plays."
    }

    func resetBaseline() async {
        guard authorizationStatus == .authorized else { return }
        isScanning = true
        defer { isScanning = false }
        let (entries, _) = await Self.readMediaLibrary()
        let fresh = PlayCountDiffEngine.makeSnapshot(from: entries)
        saveSnapshot(fresh)
        pendingPlays = []
        lastScanDate = fresh.capturedAt
        scanMessage = "Baseline reset for \(entries.count) library songs."
    }

    // MARK: - Live Now Playing (while app is in foreground)

    func refreshNowPlaying() {
        let player = MPMusicPlayerController.systemMusicPlayer
        guard player.playbackState == .playing, let item = player.nowPlayingItem,
              let title = item.title, !title.isEmpty,
              let artist = item.artist, !artist.isEmpty
        else {
            nowPlayingTrack = nil
            nowPlayingArtwork = nil
            return
        }

        let pid = String(item.persistentID)
        let raw = Track(
            artist: artist,
            title: title,
            album: item.albumTitle,
            albumArtist: item.albumArtist,
            duration: item.playbackDuration,
            persistentID: pid
        )
        let track = coordinator.corrected(raw)
        nowPlayingTrack = track
        nowPlayingArtwork = item.artwork?.image(at: CGSize(width: 120, height: 120))

        if pid != lastSentNowPlayingID {
            lastSentNowPlayingID = pid
            coordinator.sendNowPlaying(track)
        }
    }

    // MARK: - Baseline Persistence

    private func commitPendingToBaseline(_ plays: [DetectedPlay]) {
        let now = Date()
        if !latestScannedEntries.isEmpty, let previous = snapshot {
            // Merge only the committed persistent IDs so unselected pending items aren't lost.
            let committedIDs = Set(plays.map(\.persistentID))
            var merged = previous.items
            for play in plays where committedIDs.contains(play.persistentID) {
                merged[play.persistentID] = play.observedRecord
            }
            saveSnapshot(PlayCountSnapshot(capturedAt: now, items: merged))
        } else {
            var items = snapshot?.items ?? [:]
            for play in plays {
                items[play.persistentID] = play.observedRecord
            }
            saveSnapshot(PlayCountSnapshot(capturedAt: now, items: items))
        }
    }

    private func saveSnapshot(_ next: PlayCountSnapshot) {
        snapshot = next
        hasBaseline = true
        coordinator.store.save(next, filename: ScrobbleStore.snapshotFile)
    }

    // MARK: - Background Media Query

    private static func readMediaLibrary() async -> ([LibrarySongEntry], [String: UIImage]) {
        await Task.detached(priority: .userInitiated) {
            let query = MPMediaQuery.songs()
            let items = query.items ?? []
            var entries: [LibrarySongEntry] = []
            entries.reserveCapacity(items.count)
            var thumbs: [String: UIImage] = [:]

            for item in items {
                guard let title = item.title, !title.isEmpty,
                      let artist = item.artist, !artist.isEmpty
                else { continue }

                let pid = String(item.persistentID)
                let track = Track(
                    artist: artist,
                    title: title,
                    album: item.albumTitle,
                    albumArtist: item.albumArtist,
                    duration: item.playbackDuration,
                    persistentID: pid
                )
                entries.append(
                    LibrarySongEntry(
                        persistentID: pid,
                        track: track,
                        playCount: item.playCount,
                        lastPlayedDate: item.lastPlayedDate
                    )
                )
                if item.playCount > 0, let art = item.artwork?.image(at: CGSize(width: 96, height: 96)) {
                    thumbs[pid] = art
                }
            }
            return (entries, thumbs)
        }.value
    }
}
#endif
