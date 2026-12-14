import Foundation

/// A loved or hated recording from `GET /1/feedback/user/{user}/get-feedback`.
public struct RecordingFeedback: Decodable, Hashable, Identifiable, Sendable {
    public var created: Int
    public var score: Int
    public var recordingMsid: String?
    public var recordingMbid: String?
    public var trackMetadata: TrackSummary?

    public var id: String { recordingMbid ?? recordingMsid ?? "\(created)" }
    public var date: Date { Date(timeIntervalSince1970: TimeInterval(created)) }
}
