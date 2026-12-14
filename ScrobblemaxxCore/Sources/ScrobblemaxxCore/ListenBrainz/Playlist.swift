import Foundation

/// A ListenBrainz playlist in JSPF form. List endpoints return it without tracks.
public struct Playlist: Decodable, Hashable, Identifiable, Sendable {
    public var title: String
    public var identifier: String
    public var creator: String
    public var date: String
    public var annotation: String?
    /// Empty in list responses; filled in by `ListenBrainzClient.playlist(mbid:)`.
    public var track: [PlaylistTrack]

    public var id: String { identifier }

    private enum CodingKeys: String, CodingKey {
        case title, identifier, creator, date, annotation, track
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        title = try container.decode(String.self, forKey: .title)
        identifier = try container.decode(String.self, forKey: .identifier)
        creator = try container.decode(String.self, forKey: .creator)
        date = try container.decode(String.self, forKey: .date)
        annotation = try container.decodeIfPresent(String.self, forKey: .annotation)
        // List endpoints can leave the tracks out entirely.
        track = try container.decodeIfPresent([PlaylistTrack].self, forKey: .track) ?? []
    }

    /// The playlist's MBID, the last path component of `identifier`.
    public var mbid: String { URL(string: identifier)?.lastPathComponent ?? identifier }

    /// Creation date. ListenBrainz sends microseconds and a "+00:00" offset, so only the
    /// whole-second UTC prefix is parsed.
    public var created: Date? {
        guard date.count >= 19 else { return nil }
        return try? Date(String(date.prefix(19)) + "Z", strategy: .iso8601)
    }

    /// The annotation without its HTML tags and with whitespace collapsed.
    public var plainAnnotation: String? {
        guard let annotation else { return nil }
        let stripped = annotation.replacing(#/<[^>]+>/#, with: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        return stripped.isEmpty ? nil : stripped
    }
}
