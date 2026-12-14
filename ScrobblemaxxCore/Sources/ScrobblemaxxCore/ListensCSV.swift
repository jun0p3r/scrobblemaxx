import Foundation

/// Builds a CSV file of listens for spreadsheets or other tools: one row per listen with an
/// ISO 8601 time, artist, title, album, album artist, and whether it was scrobbled.
public enum ListensCSV {
    public static let header = ["Time", "Artist", "Title", "Album", "Album Artist", "Status"]

    public static func make(from entries: [ListenEntry]) -> String {
        let formatter = ISO8601DateFormatter()
        var lines = [header.map(escape).joined(separator: ",")]
        for entry in entries {
            let fields = [
                formatter.string(from: entry.date),
                entry.track.artist,
                entry.track.title,
                entry.track.album ?? "",
                entry.track.albumArtist ?? "",
                status(of: entry),
            ]
            lines.append(fields.map(escape).joined(separator: ","))
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    static func status(of entry: ListenEntry) -> String {
        switch entry.source {
        case .remote: "Scrobbled"
        case .local(let status):
            switch status {
            case .queued: "Waiting"
            case .sent, .resent: "Scrobbled"
            case .ignored: "Ignored"
            case .rejected: "Rejected"
            }
        }
    }

    /// Quotes a field when it holds a comma, quote, or line break (RFC 4180).
    static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
