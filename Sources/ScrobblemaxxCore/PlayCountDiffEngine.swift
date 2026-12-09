import Foundation

/// Normalized representation of a track in the local Apple Music library (populated from
/// `MPMediaItem` on iOS or synthetic fixtures in unit tests).
public struct LibrarySongEntry: Equatable, Sendable {
    public var persistentID: String
    public var track: Track
    public var playCount: Int
    public var lastPlayedDate: Date?

    public init(persistentID: String, track: Track, playCount: Int, lastPlayedDate: Date?) {
        self.persistentID = persistentID
        self.track = track
        self.playCount = playCount
        self.lastPlayedDate = lastPlayedDate
    }
}

/// Compares Apple Music library play counts against a stored baseline snapshot (the same
/// mechanism Last.fm's iOS app uses) to detect completed listens reliably without skipped-track noise.
public enum PlayCountDiffEngine {
    /// Minimum track duration required for scrobbling (Last.fm & ListenBrainz standard rule).
    public static let minimumTrackDuration: TimeInterval = 30

    /// Creates a fresh baseline snapshot from the user's current library without emitting scrobbles.
    public static func makeSnapshot(from entries: [LibrarySongEntry], now: Date = Date()) -> PlayCountSnapshot {
        var items: [String: PlayCountRecord] = [:]
        items.reserveCapacity(entries.count)
        for entry in entries where !entry.persistentID.isEmpty {
            items[entry.persistentID] = PlayCountRecord(
                playCount: entry.playCount,
                lastPlayedDate: entry.lastPlayedDate
            )
        }
        return PlayCountSnapshot(capturedAt: now, items: items)
    }

    /// Merges current library records into an existing snapshot while retaining entries for
    /// temporarily removed/offloaded tracks so re-adding them never re-scrobbles old counts.
    public static func mergeBaseline(
        _ previous: PlayCountSnapshot,
        with entries: [LibrarySongEntry],
        now: Date = Date()
    ) -> PlayCountSnapshot {
        var merged = previous.items
        for entry in entries where !entry.persistentID.isEmpty {
            merged[entry.persistentID] = PlayCountRecord(
                playCount: entry.playCount,
                lastPlayedDate: entry.lastPlayedDate
            )
        }
        return PlayCountSnapshot(capturedAt: now, items: merged)
    }

    /// Computes new listens by comparing `entries` against `previous`.
    /// Returns detected plays sorted newest-first with saved correction rules already applied.
    public static func diff(
        previous: PlayCountSnapshot,
        current entries: [LibrarySongEntry],
        corrections: [String: Track] = [:],
        maxDeltaPerTrack: Int = 20,
        now: Date = Date()
    ) -> [DetectedPlay] {
        var detected: [DetectedPlay] = []
        let nowEpoch = Int(now.timeIntervalSince1970)

        for entry in entries {
            guard !entry.persistentID.isEmpty,
                  entry.track.duration > minimumTrackDuration,
                  !entry.track.artist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !entry.track.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { continue }

            let previousCount: Int
            if let existing = previous.items[entry.persistentID] {
                previousCount = existing.playCount
            } else if let playedAt = entry.lastPlayedDate, playedAt > previous.capturedAt {
                // Song was added after the baseline and played since then.
                previousCount = 0
            } else {
                // Newly synced historical track; don't scrobble pre-baseline plays.
                continue
            }

            let rawDelta = entry.playCount - previousCount
            guard rawDelta > 0 else { continue }

            let playDelta = min(rawDelta, max(maxDeltaPerTrack, 1))
            let correctedTrack = ScrobbleStore.applyCorrection(to: entry.track, using: corrections)
            let observed = PlayCountRecord(playCount: entry.playCount, lastPlayedDate: entry.lastPlayedDate)

            // Apple Music's lastPlayedDate reflects when the most recent play finished.
            let latestReference = entry.lastPlayedDate ?? now
            let spacing = max(entry.track.duration, 180)

            for offset in 0..<playDelta {
                let startTime = latestReference.addingTimeInterval(
                    -(entry.track.duration + Double(offset) * spacing)
                )
                let timestamp = min(max(Int(startTime.timeIntervalSince1970), 1), nowEpoch)
                detected.append(
                    DetectedPlay(
                        persistentID: entry.persistentID,
                        original: entry.track,
                        scrobble: Scrobble(track: correctedTrack, timestamp: timestamp),
                        observedRecord: observed,
                        isSelected: true
                    )
                )
            }
        }

        return detected.sorted { $0.scrobble.timestamp > $1.scrobble.timestamp }
    }
}
