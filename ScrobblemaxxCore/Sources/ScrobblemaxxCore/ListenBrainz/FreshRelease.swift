/// A recently released album or single from `GET /1/explore/fresh-releases/`.
public struct FreshRelease: Decodable, Hashable, Identifiable, Sendable {
    public var artistCreditName: String
    public var releaseName: String
    public var releaseDate: String
    public var releaseGroupPrimaryType: String?
    public var releaseMbid: String?
    public var caaId: Int64?
    public var caaReleaseMbid: String?

    public var id: String { releaseMbid ?? "\(artistCreditName)|\(releaseName)" }
    public var coverArt: CoverArtRef? { CoverArtRef(releaseMBID: caaReleaseMbid, caaID: caaId) }
}
