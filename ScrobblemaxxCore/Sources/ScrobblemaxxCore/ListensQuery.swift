import Foundation

/// Pure merge/filter logic for the Listens browser, kept separate for unit testing.
public enum ListensQuery {
    /// Merges server listens with local history, newest first. Every server listen is kept, even
    /// repeats with the same time and title (imports can create those). A local item is dropped
    /// when the server already has a listen with the same time, artist, and title, since that
    /// means the scrobble already arrived.
    public static func merge(remote: [RemoteListen], history: [HistoryItem], feedback: [String: ListenFeedback] = [:]) -> [ListenEntry] {
        var onServer = Set<String>()
        var idCounts: [String: Int] = [:]
        var entries: [ListenEntry] = []
        for listen in remote {
            onServer.insert(dedupeKey(listen.listenedAt, listen.track))
            // Exact duplicates share `listen.id`; number repeats so every row has its own id.
            let occurrence = idCounts[listen.id, default: 0]
            idCounts[listen.id] = occurrence + 1
            entries.append(ListenEntry(
                id: occurrence == 0 ? "lb-\(listen.id)" : "lb-\(listen.id)#\(occurrence)",
                track: listen.track,
                timestamp: listen.listenedAt,
                source: .remote,
                recordingMSID: listen.recordingMSID,
                feedback: listen.recordingMSID.flatMap { feedback[$0] } ?? .none
            ))
        }
        for item in history {
            guard !onServer.contains(dedupeKey(item.scrobble.timestamp, item.scrobble.track)) else { continue }
            entries.append(ListenEntry(
                id: item.id.uuidString,
                track: item.scrobble.track,
                timestamp: item.scrobble.timestamp,
                source: .local(item.status),
                historyID: item.id
            ))
        }
        return entries.sorted { $0.timestamp > $1.timestamp }
    }

    public static func apply(_ entries: [ListenEntry], search: String, filter: ListensFilter) -> [ListenEntry] {
        let needle = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.filter { entry in
            switch filter {
            case .all: break
            case .scrobbled: guard entry.isScrobbled else { return false }
            case .pending: guard entry.isPending else { return false }
            case .failed: guard entry.isFailed else { return false }
            case .loved: guard entry.feedback == .love else { return false }
            case .hated: guard entry.feedback == .hate else { return false }
            }
            guard !needle.isEmpty else { return true }
            return entry.track.title.localizedStandardContains(needle)
                || entry.track.artist.localizedStandardContains(needle)
                || (entry.track.album?.localizedStandardContains(needle) ?? false)
        }
    }

    /// How a local scrobble is matched to its copy on the server. Case is ignored because
    /// servers may normalize capitalization.
    private static func dedupeKey(_ timestamp: Int, _ track: Track) -> String {
        "\(timestamp)|\(track.artist.lowercased())|\(track.title.lowercased())"
    }
}
