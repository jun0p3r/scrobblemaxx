import Foundation

/// One row in the Listens browser: either a listen fetched from ListenBrainz, or a local
/// history item that the server doesn't have (yet).
public struct ListenEntry: Identifiable, Equatable, Sendable {
    public enum Source: Equatable, Sendable {
        case remote
        case local(HistoryItem.Status)
    }

    public var id: String
    public var track: Track
    public var timestamp: Int
    public var source: Source
    public var historyID: UUID?
    public var recordingMSID: String?
    public var feedback: ListenFeedback

    public var date: Date { Date(timeIntervalSince1970: TimeInterval(timestamp)) }

    /// True when at least one service accepted the listen.
    public var isScrobbled: Bool {
        switch source {
        case .remote: return true
        case .local(let status): return status == .sent || status == .resent
        }
    }

    public var isPending: Bool { source == .local(.queued) }
    public var isFailed: Bool { source == .local(.rejected) || source == .local(.ignored) }

    // Sortable projections for table columns.
    public var title: String { track.title }
    public var artist: String { track.artist }
    public var album: String { track.album ?? "" }

    public init(
        id: String,
        track: Track,
        timestamp: Int,
        source: Source,
        historyID: UUID? = nil,
        recordingMSID: String? = nil,
        feedback: ListenFeedback = .none
    ) {
        self.id = id
        self.track = track
        self.timestamp = timestamp
        self.source = source
        self.historyID = historyID
        self.recordingMSID = recordingMSID
        self.feedback = feedback
    }
}
