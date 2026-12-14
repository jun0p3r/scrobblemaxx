import Combine
import Foundation

/// One row in the Listens browser: either a listen fetched from ListenBrainz, or a local
/// history item that the server doesn't have (yet).
public struct ListenEntry: Identifiable, Equatable, Sendable {
    public enum Source: Equatable, Sendable {
        case remote
        case local(HistoryItem.Status)
    }

    public var id: String
    public var track: Track
    public var timestamp: Int
    public var source: Source
    public var historyID: UUID?
    public var recordingMSID: String?
    public var feedback: ListenFeedback

    public var date: Date { Date(timeIntervalSince1970: TimeInterval(timestamp)) }

    /// True when at least one service accepted the listen.
    public var isScrobbled: Bool {
        switch source {
        case .remote: return true
        case .local(let status): return status == .sent || status == .resent
        }
    }

    public var isPending: Bool { source == .local(.queued) }
    public var isFailed: Bool { source == .local(.rejected) || source == .local(.ignored) }

    // Sortable projections for table columns.
    public var title: String { track.title }
    public var artist: String { track.artist }
    public var album: String { track.album ?? "" }

    public init(
        id: String,
        track: Track,
        timestamp: Int,
        source: Source,
        historyID: UUID? = nil,
        recordingMSID: String? = nil,
        feedback: ListenFeedback = .none
    ) {
        self.id = id
        self.track = track
        self.timestamp = timestamp
        self.source = source
        self.historyID = historyID
        self.recordingMSID = recordingMSID
        self.feedback = feedback
    }
}

public enum ListensFilter: String, CaseIterable, Identifiable, Sendable {
    case all, scrobbled, pending, failed, loved, hated

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "All Listens"
        case .scrobbled: return "Scrobbled"
        case .pending: return "Waiting to Send"
        case .failed: return "Rejected"
        case .loved: return "Loved"
        case .hated: return "Hated"
        }
    }

    public var symbol: String {
        switch self {
        case .all: return "music.note.list"
        case .scrobbled: return "checkmark.circle"
        case .pending: return "clock"
        case .failed: return "xmark.octagon"
        case .loved: return "heart"
        case .hated: return "heart.slash"
        }
    }
}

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
            return entry.track.title.localizedCaseInsensitiveContains(needle)
                || entry.track.artist.localizedCaseInsensitiveContains(needle)
                || (entry.track.album?.localizedCaseInsensitiveContains(needle) ?? false)
        }
    }

    private static func dedupeKey(_ timestamp: Int, _ title: String) -> String {
        "\(timestamp)|\(title.lowercased())"
    }
}

/// Loads the user's listens from ListenBrainz page by page and merges them with local history.
/// Without a ListenBrainz login it shows local history only.
@MainActor
public final class ListensBrowserModel: ObservableObject {
    @Published public private(set) var remote: [RemoteListen] = []
    @Published public private(set) var feedback: [String: ListenFeedback] = [:]
    @Published public private(set) var serverCount: Int?
    @Published public private(set) var isLoading = false
    @Published public private(set) var reachedEnd = false
    @Published public private(set) var errorMessage: String?

    public let coordinator: ScrobbleCoordinator
    private var forward: AnyCancellable?
    private var isSample = false
    private static let pageSize = 100

    public init(coordinator: ScrobbleCoordinator) {
        self.coordinator = coordinator
        forward = coordinator.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    public var isRemoteAvailable: Bool {
        coordinator.listenBrainzClient != nil && coordinator.credentials.listenBrainzUsername != nil
    }

    /// Display name of where listens come from, e.g. "ListenBrainz.org" or a self-hosted host.
    public var sourceName: String {
        guard let client = coordinator.listenBrainzClient else { return "This Device" }
        return client.isOfficialServer ? "ListenBrainz.org" : (client.baseURL.host ?? "ListenBrainz")
    }

    public var entries: [ListenEntry] {
        ListensQuery.merge(remote: remote, history: coordinator.history, feedback: feedback)
    }

    /// Server count plus local listens the server hasn't received.
    public var totalCount: Int {
        let all = entries
        guard let serverCount else { return all.count }
        return serverCount + all.filter { $0.source != .remote }.count
    }

    public func reload() async {
        guard !isSample else { return }
        guard let client = coordinator.listenBrainzClient,
              let username = coordinator.credentials.listenBrainzUsername
        else {
            remote = []
            serverCount = nil
            reachedEnd = true
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let page = client.listens(username: username, count: Self.pageSize)
            async let count = try? client.listenCount(username: username)
            let listens = try await page
            remote = listens
            serverCount = await count
            reachedEnd = listens.count < Self.pageSize
            await loadFeedback(for: listens, client: client, username: username)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func loadMore() async {
        guard !isLoading, !reachedEnd,
              let client = coordinator.listenBrainzClient,
              let username = coordinator.credentials.listenBrainzUsername,
              let oldest = remote.last?.listenedAt
        else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let listens = try await client.listens(username: username, before: oldest, count: Self.pageSize)
            remote.append(contentsOf: listens)
            reachedEnd = listens.count < Self.pageSize
            await loadFeedback(for: listens, client: client, username: username)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Sets love/hate on a server listen. Tapping the active value again clears it.
    public func toggleFeedback(_ value: ListenFeedback, for entry: ListenEntry) async {
        guard let msid = entry.recordingMSID, let client = coordinator.listenBrainzClient else { return }
        let previous = feedback[msid] ?? .none
        let next: ListenFeedback = previous == value ? .none : value
        feedback[msid] = next
        do {
            try await client.submitFeedback(next, recordingMSID: msid)
        } catch {
            feedback[msid] = previous
            errorMessage = error.localizedDescription
        }
    }

    /// Records a listen by hand, sent to every connected service.
    public func addListen(_ track: Track, at date: Date) {
        coordinator.enqueueScrobble(original: track, scrobble: Scrobble(track: track, timestamp: Int(date.timeIntervalSince1970)))
    }

    /// Shows fixed listens instead of loading from the server. For SwiftUI previews.
    public func showSample(_ listens: [RemoteListen], serverCount: Int, feedback: [String: ListenFeedback] = [:]) {
        isSample = true
        remote = listens
        self.serverCount = serverCount
        self.feedback = feedback
        reachedEnd = true
    }

    /// Listens matching the "browserStaging" Sketch mocks, for previews.
    public static var sampleListens: [RemoteListen] {
        let rows: [(String, String, String, Double)] = [
            ("3 Libras", "Mer de Noms", "A Perfect Circle", 219),
            ("Glass Harbor", "Tidewater Lights", "The Paper Cranes", 192),
            ("Neon Pastures", "Midnight Acreage", "Juniper Static", 245),
            ("Low Orbit", "Satellite Summer", "Mesa Radio", 178),
            ("Cold Coffee Club", "Weekday Ghosts", "Hollis & the Dials", 227),
            ("Signal Fires", "Tidewater Lights", "The Paper Cranes", 201),
            ("Dust Jacket", "Borrowed Shelves", "Copperline Union", 188),
            ("Velvet Interstate", "Mile Marker 9", "Desert Postcards", 254),
            ("Swim Team", "Chlorine", "Kid Satellite", 163),
            ("Antenna Weather", "Satellite Summer", "Mesa Radio", 210),
            ("Paper Moons", "Borrowed Shelves", "Copperline Union", 199),
            ("Overpass", "Mile Marker 9", "Desert Postcards", 236),
            ("Static Bloom", "Midnight Acreage", "Juniper Static", 221),
            ("Lighthouse Keeper", "Tidewater Lights", "The Paper Cranes", 268),
            ("Rec Room Tapes", "Weekday Ghosts", "Hollis & the Dials", 184),
            ("Saltwater Radio", "Chlorine", "Kid Satellite", 172),
            ("Last Call Lanterns", "Mile Marker 9", "Desert Postcards", 243),
        ]
        let start = Int(Date().timeIntervalSince1970) - 86_400
        return rows.enumerated().map { index, row in
            RemoteListen(
                listenedAt: start - index * 240,
                track: Track(artist: row.2, title: row.0, album: row.1, duration: row.3),
                recordingMSID: "sample-\(index)"
            )
        }
    }

    private func loadFeedback(for listens: [RemoteListen], client: ListenBrainzClient, username: String) async {
        let ids = Array(Set(listens.compactMap(\.recordingMSID)))
        guard !ids.isEmpty else { return }
        // Keep the query string well under typical URL length limits.
        for start in stride(from: 0, to: ids.count, by: 50) {
            let chunk = Array(ids[start..<min(start + 50, ids.count)])
            if let result = try? await client.feedback(username: username, recordingMSIDs: chunk) {
                feedback.merge(result) { _, new in new }
            }
        }
    }
}
