/// A release whose cover art is close to a chosen color (Huesound).
public struct ColorRelease: Decodable, Hashable, Identifiable, Sendable {
    public var artistName: String
    public var releaseName: String
    public var releaseMbid: String
    public var caaId: Int64?

    public var id: String { releaseMbid }
    public var coverArt: CoverArtRef? { CoverArtRef(releaseMBID: releaseMbid, caaID: caaId) }
}
