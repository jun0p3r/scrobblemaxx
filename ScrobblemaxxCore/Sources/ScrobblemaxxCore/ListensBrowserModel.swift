import Combine
import Foundation

/// Loads the user's listens from ListenBrainz page by page and merges them with local history.
/// Without a ListenBrainz login it shows local history only.
@MainActor
public final class ListensBrowserModel: ObservableObject {
    @Published public private(set) var remote: [RemoteListen] = [] {
        didSet { rebuildEntries() }
    }
    @Published public private(set) var feedback: [String: ListenFeedback] = [:] {
        didSet { rebuildEntries() }
    }
    @Published public private(set) var serverCount: Int?
    @Published public private(set) var isLoading = false
    @Published public private(set) var reachedEnd = false
    /// Why the last reload failed; shown in place of the list when there is nothing to show.
    @Published public private(set) var errorMessage: String?
    /// A failure from something the user did (love/hate, loading more). Shown as an alert.
    @Published public var alertMessage: String?

    /// Server listens merged with local history, newest first. Rebuilt only when an input changes.
    @Published public private(set) var entries: [ListenEntry] = [] {
        didSet {
            nonRemoteEntryCount = entries.count { $0.source != .remote }
            rebuildVisible()
        }
    }
    /// `entries` after search, filter, and sort. This is what the lists display.
    @Published public private(set) var visibleEntries: [ListenEntry] = []

    private var nonRemoteEntryCount = 0

    @Published public var searchText = "" {
        didSet { rebuildVisible() }
    }
    @Published public var filter: ListensFilter = .all {
        didSet { rebuildVisible() }
    }
    @Published public var sortOrder = [KeyPathComparator(\ListenEntry.timestamp, order: .reverse)] {
        didSet { rebuildVisible() }
    }

    public let coordinator: ScrobbleCoordinator
    private var subscriptions = Set<AnyCancellable>()
    private var isSample = false
    private var loadGeneration = 0
    private var inFlightFeedback = Set<String>()
    private static let pageSize = 100

    public init(coordinator: ScrobbleCoordinator) {
        self.coordinator = coordinator
        // Views read account state (e.g. whether any service is connected) through the coordinator.
        coordinator.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        // `$history` publishes the incoming value before the property changes, so merge that value.
        coordinator.$history
            .sink { [weak self] history in self?.rebuildEntries(history: history) }
            .store(in: &subscriptions)
        // When the ListenBrainz account or server changes, drop the old account's listens and
        // load the new one's, so another account's data never stays on screen.
        coordinator.$credentials
            .map { "\($0.listenBrainzURL)|\($0.listenBrainzUsername ?? "")|\($0.isListenBrainzLoggedIn)" }
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in self?.accountDidChange() }
            .store(in: &subscriptions)
    }

    private func accountDidChange() {
        guard !isSample else { return }
        loadGeneration += 1
        remote = []
        feedback = [:]
        serverCount = nil
        errorMessage = nil
        alertMessage = nil
        reachedEnd = false
        inFlightFeedback.removeAll()
        Task { await reload() }
    }

    public var isRemoteAvailable: Bool {
        coordinator.listenBrainzClient != nil && coordinator.credentials.listenBrainzUsername != nil
    }

    /// Display name of where listens come from, e.g. "ListenBrainz.org" or a self-hosted host.
    public var sourceName: String {
        guard let client = coordinator.listenBrainzClient else { return "This Device" }
        return client.isOfficialServer ? "ListenBrainz.org" : (client.baseURL.host ?? "ListenBrainz")
    }

    public var isFiltered: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || filter != .all
    }

    /// Server count plus local listens the server hasn't received.
    public var totalCount: Int {
        guard let serverCount else { return entries.count }
        return serverCount + nonRemoteEntryCount
    }

    public func reload() async {
        guard !isSample else { return }
        loadGeneration += 1
        let generation = loadGeneration
        guard let client = coordinator.listenBrainzClient,
              let username = coordinator.credentials.listenBrainzUsername
        else {
            remote = []
            feedback = [:]
            serverCount = nil
            errorMessage = nil
            reachedEnd = true
            isLoading = false
            return
        }
        isLoading = true
        errorMessage = nil
        defer {
            if generation == loadGeneration { isLoading = false }
        }
        do {
            async let page = client.listens(username: username, count: Self.pageSize)
            async let count = try? client.listenCount(username: username)
            let listens = try await page
            let total = await count
            guard generation == loadGeneration else { return }
            remote = listens
            serverCount = total
            reachedEnd = listens.count < Self.pageSize
            await loadFeedback(for: listens, client: client, username: username, generation: generation, replace: true)
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            guard generation == loadGeneration else { return }
            errorMessage = error.localizedDescription
            if !remote.isEmpty { alertMessage = error.localizedDescription }
        }
    }

    public func loadMore() async {
        guard !isLoading, !reachedEnd,
              let client = coordinator.listenBrainzClient,
              let username = coordinator.credentials.listenBrainzUsername,
              let oldest = remote.last?.listenedAt
        else { return }
        let generation = loadGeneration
        isLoading = true
        defer {
            if generation == loadGeneration { isLoading = false }
        }
        do {
            let listens = try await client.listens(username: username, before: oldest, count: Self.pageSize)
            guard generation == loadGeneration else { return }
            remote.append(contentsOf: listens)
            reachedEnd = listens.count < Self.pageSize
            await loadFeedback(for: listens, client: client, username: username, generation: generation, replace: false)
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            guard generation == loadGeneration else { return }
            alertMessage = error.localizedDescription
        }
    }

    /// Sets love/hate on a server listen. Tapping the active value again clears it.
    public func toggleFeedback(_ value: ListenFeedback, for entry: ListenEntry) async {
        guard let msid = entry.recordingMSID,
              let client = coordinator.listenBrainzClient,
              !inFlightFeedback.contains(msid)
        else { return }
        inFlightFeedback.insert(msid)
        defer { inFlightFeedback.remove(msid) }
        let previous = feedback[msid] ?? .none
        let next: ListenFeedback = previous == value ? .none : value
        feedback[msid] = next
        do {
            try await client.submitFeedback(next, recordingMSID: msid)
        } catch {
            feedback[msid] = previous
            alertMessage = error.localizedDescription
        }
    }

    /// Deletes a server listen from ListenBrainz and removes it from the list. Failures are
    /// reported through `alertMessage`.
    public func deleteListen(_ entry: ListenEntry) async {
        guard let msid = entry.recordingMSID, let client = coordinator.listenBrainzClient else { return }
        do {
            try await client.deleteListen(listenedAt: entry.timestamp, recordingMSID: msid)
            if let index = remote.firstIndex(where: { $0.listenedAt == entry.timestamp && $0.recordingMSID == msid }) {
                remote.remove(at: index)
            }
            serverCount = serverCount.map { max(0, $0 - 1) }
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    /// Cancels a listen that is still waiting to be sent.
    public func cancelPending(_ entry: ListenEntry) {
        guard let id = entry.historyID else { return }
        if !coordinator.cancelQueuedScrobble(id: id) {
            alertMessage = "This scrobble is already being sent, so it can't be cancelled."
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
        let start = Int(Date.now.timeIntervalSince1970) - 86_400
        return rows.enumerated().map { index, row in
            RemoteListen(
                listenedAt: start - index * 240,
                track: Track(artist: row.2, title: row.0, album: row.1, duration: row.3),
                recordingMSID: "sample-\(index)"
            )
        }
    }

    private func rebuildEntries(history: [HistoryItem]? = nil) {
        entries = ListensQuery.merge(remote: remote, history: history ?? coordinator.history, feedback: feedback)
    }

    private func rebuildVisible() {
        visibleEntries = ListensQuery.apply(entries, search: searchText, filter: filter).sorted(using: sortOrder)
    }

    private func loadFeedback(
        for listens: [RemoteListen],
        client: ListenBrainzClient,
        username: String,
        generation: Int,
        replace: Bool
    ) async {
        let ids = Array(Set(listens.compactMap(\.recordingMSID)))
        var fetched: [String: ListenFeedback] = [:]
        // Keep the query string well under typical URL length limits.
        for start in stride(from: 0, to: ids.count, by: 50) {
            let chunk = Array(ids[start..<min(start + 50, ids.count)])
            do {
                let result = try await client.feedback(username: username, recordingMSIDs: chunk)
                fetched.merge(result) { _, new in new }
            } catch {
                if replace { return }
                continue
            }
        }
        guard generation == loadGeneration else { return }
        if replace {
            feedback = fetched
        } else if !fetched.isEmpty {
            feedback.merge(fetched) { _, new in new }
        }
    }
}
