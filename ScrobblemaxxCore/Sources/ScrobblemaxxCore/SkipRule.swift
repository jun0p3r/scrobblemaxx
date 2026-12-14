import Foundation

/// A rule that keeps matching tracks from being scrobbled, for example an artist used for
/// white noise or a podcast-like album. Matching ignores case and accents.
public struct SkipRule: Codable, Equatable, Hashable, Identifiable, Sendable {
    public enum Field: String, Codable, CaseIterable, Identifiable, Sendable {
        case artist, title, album

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .artist: "Artist"
            case .title: "Title"
            case .album: "Album"
            }
        }
    }

    public var id: UUID
    public var field: Field
    /// Text the field must contain.
    public var text: String

    public init(id: UUID = UUID(), field: Field, text: String) {
        self.id = id
        self.field = field
        self.text = text
    }

    public func matches(_ track: Track) -> Bool {
        let needle = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return false }
        let value: String? = switch field {
        case .artist: track.artist
        case .title: track.title
        case .album: track.album
        }
        guard let value else { return false }
        return value.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}
