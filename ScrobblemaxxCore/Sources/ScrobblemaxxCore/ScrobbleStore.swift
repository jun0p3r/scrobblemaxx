import Foundation

/// Shared JSON file persistence. Uses `Application Support/LastfmScrobbler/` so existing
/// macOS history, offline queue, and correction rules carry over seamlessly.
public struct ScrobbleStore: Sendable {
    public let directory: URL

    public static let shared: ScrobbleStore = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("LastfmScrobbler", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return ScrobbleStore(directory: dir)
    }()

    public init(directory: URL) {
        self.directory = directory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    public func load<T: Decodable>(_ type: T.Type, filename: String) -> T? {
        guard let data = try? Data(contentsOf: directory.appendingPathComponent(filename)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    public func save<T: Encodable>(_ value: T, filename: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: directory.appendingPathComponent(filename), options: .atomic)
    }

    // MARK: - Canonical filenames

    public static let queueFile = "queue.json"
    public static let historyFile = "history.json"
    public static let correctionsFile = "corrections.json"
    public static let snapshotFile = "playcount_snapshot.json"

    // MARK: - Metadata corrections

    public static func correctionKey(for track: Track) -> String {
        [track.artist, track.title, track.album ?? ""]
            .map { $0.lowercased() }
            .joined(separator: "|")
    }

    public static func applyCorrection(to raw: Track, using corrections: [String: Track]) -> Track {
        guard let fix = corrections[correctionKey(for: raw)] else { return raw }
        var corrected = raw
        corrected.artist = fix.artist
        corrected.title = fix.title
        corrected.album = fix.album
        corrected.albumArtist = fix.albumArtist
        return corrected
    }
}
