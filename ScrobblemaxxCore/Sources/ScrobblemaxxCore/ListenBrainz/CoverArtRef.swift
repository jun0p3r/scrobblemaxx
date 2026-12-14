import Foundation

/// Points at a release's front cover in the Cover Art Archive.
public struct CoverArtRef: Hashable, Sendable {
    public var releaseMBID: String
    public var caaID: Int64

    public init(releaseMBID: String, caaID: Int64) {
        self.releaseMBID = releaseMBID
        self.caaID = caaID
    }

    /// Builds a reference from the `caa_release_mbid` and `caa_id` pair ListenBrainz returns.
    public init?(releaseMBID: String?, caaID: Int64?) {
        guard let releaseMBID, let caaID else { return nil }
        self.init(releaseMBID: releaseMBID, caaID: caaID)
    }

    /// Thumbnail URL; the archive serves 250, 500, and 1200 pixel sizes.
    public func url(size: Int = 250) -> URL? {
        URL(string: "https://coverartarchive.org/release/\(releaseMBID)/\(caaID)-\(size).jpg")
    }
}
