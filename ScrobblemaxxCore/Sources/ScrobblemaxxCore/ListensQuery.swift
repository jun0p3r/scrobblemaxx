import Foundation

/// Pure merge/filter logic for the Listens browser, kept separate for unit testing.
public enum ListensQuery {
    /// Merges server listens with local history, newest first. A local item is dropped when the
    /// server already has a listen with the same timestamp and title.
    public static func merge(remote: [RemoteListen], history: [HistoryItem], feedback: [String: ListenFeedback] = [:]) -> [ListenEntry] {
        var seen = Set<String>()
        var entries: [ListenEntry] = []
        for listen in remote {
            let key = dedupeKey(listen.listenedAt, listen.track.title)
            guard seen.insert(key).inserted else { continue }
            entries.append(ListenEntry(
                id: "lb-\(listen.listenedAt)-\(listen.recordingMSID ?? listen.track.title)",
                track: listen.track,
                timestamp: listen.listenedAt,
                source: .remote,
                recordingMSID: listen.recordingMSID,
                feedback: listen.recordingMSID.flatMap { feedback[$0] } ?? .none
            ))
        }
        for item in history {
            let key = dedupeKey(item.scrobble.timestamp, item.scrobble.track.title)
            guard !seen.contains(key) else { continue }
            seen.insert(key)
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

    private static func dedupeKey(_ timestamp: Int, _ title: String) -> String {
        "\(timestamp)|\(title.lowercased())"
    }
}
