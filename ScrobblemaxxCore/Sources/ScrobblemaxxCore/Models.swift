import Foundation

public struct Track: Codable, Equatable, Sendable {
    public var artist: String
    public var title: String
    public var album: String?
    public var albumArtist: String?
    public var duration: TimeInterval   // seconds
    public var persistentID: String?

    public init(
        artist: String,
        title: String,
        album: String? = nil,
        albumArtist: String? = nil,
        duration: TimeInterval,
        persistentID: String? = nil
    ) {
        self.artist = artist
        self.title = title
        self.album = album
        self.albumArtist = albumArtist
        self.duration = duration
        self.persistentID = persistentID
    }
}

public struct Scrobble: Codable, Equatable, Sendable {
    public var track: Track
    public var timestamp: Int           // unix time the track started playing

    public init(track: Track, timestamp: Int) {
        self.track = track
        self.timestamp = timestamp
    }
}

public enum ScrobbleService: String, Codable, CaseIterable, Hashable, Sendable {
    case lastfm
    case listenBrainz

    public var displayName: String {
        switch self {
        case .lastfm: return "Last.fm"
        case .listenBrainz: return "ListenBrainz"
        }
    }
}

public struct HistoryItem: Codable, Identifiable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable {
        case queued, sent, resent, ignored, rejected
    }

    public var id: UUID
    public var original: Track          // metadata as Music reported it (used for correction rules)
    public var scrobble: Scrobble       // what was / will be sent
    public var status: Status
    public var deliveredTo: Set<ScrobbleService>?

    public var date: Date { Date(timeIntervalSince1970: TimeInterval(scrobble.timestamp)) }

    public init(
        id: UUID = UUID(),
        original: Track,
        scrobble: Scrobble,
        status: Status,
        deliveredTo: Set<ScrobbleService>? = nil
    ) {
        self.id = id
        self.original = original
        self.scrobble = scrobble
        self.status = status
        self.deliveredTo = deliveredTo
    }
}

public struct QueuedScrobble: Codable, Equatable, Sendable {
    public var id: UUID                 // matches a HistoryItem
    public var scrobble: Scrobble
    /// Services still waiting to receive this scrobble. `nil` for legacy or unassigned items.
    public var services: Set<ScrobbleService>?
    /// Tracks whether at least one service already accepted this scrobble.
    public var hadSuccess: Bool?

    public init(
        id: UUID,
        scrobble: Scrobble,
        services: Set<ScrobbleService>? = nil,
        hadSuccess: Bool? = nil
    ) {
        self.id = id
        self.scrobble = scrobble
        self.services = services
        self.hadSuccess = hadSuccess
    }
}

public enum EditTarget: Equatable, Sendable {
    case current
    case history(UUID)
}

/// Snapshot of a single library item's play count and last-played date, used by iOS play-count diffing.
public struct PlayCountRecord: Codable, Equatable, Sendable {
    public var playCount: Int
    public var lastPlayedDate: Date?

    public init(playCount: Int, lastPlayedDate: Date?) {
        self.playCount = playCount
        self.lastPlayedDate = lastPlayedDate
    }
}

/// A full library snapshot keyed by persistent track ID.
public struct PlayCountSnapshot: Codable, Equatable, Sendable {
    public var capturedAt: Date
    public var items: [String: PlayCountRecord]

    public init(capturedAt: Date = Date(), items: [String: PlayCountRecord] = [:]) {
        self.capturedAt = capturedAt
        self.items = items
    }
}

/// A single play detected by comparing current library play counts against the previous snapshot.
public struct DetectedPlay: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var persistentID: String
    public var original: Track
    public var scrobble: Scrobble
    /// The library play-count snapshot value that produced this detected play.
    public var observedRecord: PlayCountRecord
    public var isSelected: Bool

    public var date: Date { Date(timeIntervalSince1970: TimeInterval(scrobble.timestamp)) }

    public init(
        id: UUID = UUID(),
        persistentID: String,
        original: Track,
        scrobble: Scrobble,
        observedRecord: PlayCountRecord,
        isSelected: Bool = true
    ) {
        self.id = id
        self.persistentID = persistentID
        self.original = original
        self.scrobble = scrobble
        self.observedRecord = observedRecord
        self.isSelected = isSelected
    }
}
