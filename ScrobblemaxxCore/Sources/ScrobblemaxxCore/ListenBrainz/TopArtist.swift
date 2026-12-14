/// An artist in a user's top-artists statistics.
public struct TopArtist: Decodable, Hashable, Identifiable, Sendable {
    public var artistName: String
    public var artistMbid: String?
    public var listenCount: Int

    public var id: String { artistMbid ?? artistName }
}
