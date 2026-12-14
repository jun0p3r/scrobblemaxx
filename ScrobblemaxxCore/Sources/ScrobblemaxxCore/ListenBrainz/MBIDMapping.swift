/// MusicBrainz identifiers ListenBrainz attached to a track.
public struct MBIDMapping: Decodable, Hashable, Sendable {
    public var recordingMbid: String?
    public var releaseMbid: String?
    public var caaId: Int64?
    public var caaReleaseMbid: String?

    public var coverArt: CoverArtRef? { CoverArtRef(releaseMBID: caaReleaseMbid, caaID: caaId) }
}
