/// A track in a user's top-recordings statistics.
public struct TopRecording: Decodable, Hashable, Identifiable, Sendable {
    public var trackName: String
    public var artistName: String
    public var releaseName: String?
    public var listenCount: Int
    public var recordingMbid: String?
    public var caaId: Int64?
    public var caaReleaseMbid: String?

    public var id: String { recordingMbid ?? "\(artistName)|\(trackName)" }
    public var coverArt: CoverArtRef? { CoverArtRef(releaseMBID: caaReleaseMbid, caaID: caaId) }
}
