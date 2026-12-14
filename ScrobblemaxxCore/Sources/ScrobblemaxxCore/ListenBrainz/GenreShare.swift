/// A genre's share of a year's listening.
public struct GenreShare: Decodable, Hashable, Identifiable, Sendable {
    public var genre: String
    public var genreCountPercent: Double

    public var id: String { genre }
}
