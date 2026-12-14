import Foundation

/// A track inside a JSPF playlist.
public struct PlaylistTrack: Decodable, Hashable, Identifiable, Sendable {
    public var title: String
    public var creator: String
    public var album: String?
    /// Milliseconds.
    public var duration: Int?
    /// MusicBrainz recording URLs. ListenBrainz sends an array; JSPF also allows a single string.
    public var identifier: [String]

    public var id: String { identifier.first ?? "\(creator)|\(title)" }

    private enum CodingKeys: String, CodingKey {
        case title, creator, album, duration, identifier
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? "Untitled"
        creator = try container.decodeIfPresent(String.self, forKey: .creator) ?? ""
        album = try container.decodeIfPresent(String.self, forKey: .album)
        duration = try container.decodeIfPresent(Int.self, forKey: .duration)
        if let many = try? container.decode([String].self, forKey: .identifier) {
            identifier = many
        } else if let one = try? container.decode(String.self, forKey: .identifier) {
            identifier = [one]
        } else {
            identifier = []
        }
    }
}
