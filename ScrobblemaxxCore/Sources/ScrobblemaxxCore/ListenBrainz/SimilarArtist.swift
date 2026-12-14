/// An artist related to another, from the ListenBrainz Labs similar-artists dataset.
public struct SimilarArtist: Decodable, Hashable, Identifiable, Sendable {
    public var artistMbid: String
    public var name: String
    public var comment: String?
    public var type: String?
    public var score: Int

    public var id: String { artistMbid }
}
