/// An album in a user's top-release-groups statistics.
public struct TopReleaseGroup: Decodable, Hashable, Identifiable, Sendable {
    public var releaseGroupName: String
    public var artistName: String
    public var listenCount: Int
    public var releaseGroupMbid: String?
    public var caaId: Int64?
    public var caaReleaseMbid: String?

    public var id: String { releaseGroupMbid ?? "\(artistName)|\(releaseGroupName)" }
    public var coverArt: CoverArtRef? { CoverArtRef(releaseMBID: caaReleaseMbid, caaID: caaId) }
}
