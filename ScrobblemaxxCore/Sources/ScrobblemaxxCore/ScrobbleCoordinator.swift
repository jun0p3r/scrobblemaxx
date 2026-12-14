import Foundation

/// Shared `@MainActor` scrobbling coordinator used by both the macOS menu-bar app and the iOS app.
/// Owns authentication, dual-service submission (ListenBrainz + Last.fm), offline queueing,
/// scrobble history, and persistent metadata correction rules.
@MainActor
public final class ScrobbleCoordinator: ObservableObject {
    @Published public private(set) var credentials: Credentials {
        didSet { onStateChanged?() }
    }
    @Published public private(set) var pendingToken: String? {
        didSet { onStateChanged?() }
    }
    @Published public private(set) var hasCompletedOnboarding: Bool {
        didSet { onStateChanged?() }
    }

    @Published public private(set) var history: [HistoryItem] = [] {
        didSet { onStateChanged?() }
    }
    @Published public private(set) var queue: [QueuedScrobble] = [] {
        didSet { onStateChanged?() }
    }
    @Published public private(set) var corrections: [String: Track] = [:] {
        didSet { onStateChanged?() }
    }

    @Published public private(set) var status: String = "" {
        didSet { onStateChanged?() }
    }
    @Published public private(set) var lastfmStatus: String = "" {
        didSet { onStateChanged?() }
    }
    @Published public private(set) var listenBrainzStatus: String = "" {
        didSet { onStateChanged?() }
    }

    public let store: ScrobbleStore
    public var onStateChanged: (() -> Void)?
    public var onLastfmCredentialsChanged: (() -> Void)?

    /// Tracks loved from the app since launch, keyed by `loveKey(for:)`.
    @Published public private(set) var lovedTrackKeys: Set<String> = []

    public func isLoved(_ track: Track) -> Bool {
        lovedTrackKeys.contains(Self.loveKey(for: track))
    }

    private static func loveKey(for track: Track) -> String {
        "\(track.artist.lowercased())|\(track.title.lowercased())"
    }

    private var flushing = false
    private let defaults: UserDefaults

    public init(store: ScrobbleStore = .shared, defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults

        let loadedCreds = Keychain.load()
        self.credentials = loadedCreds

        let storedOnboarding = defaults.bool(forKey: "hasCompletedOnboarding")
        let alreadySetUp = storedOnboarding || loadedCreds.isLoggedIn
        self.hasCompletedOnboarding = alreadySetUp
        if alreadySetUp && !storedOnboarding {
            defaults.set(true, forKey: "hasCompletedOnboarding")
        }

        self.queue = store.load([QueuedScrobble].self, filename: ScrobbleStore.queueFile)
            ?? store.load([Scrobble].self, filename: ScrobbleStore.queueFile)?.map {
                QueuedScrobble(id: UUID(), scrobble: $0)
            }
            ?? []
        self.history = store.load([HistoryItem].self, filename: ScrobbleStore.historyFile) ?? []
        self.corrections = store.load([String: Track].self, filename: ScrobbleStore.correctionsFile) ?? [:]
    }

    // MARK: - Clients & Service Metadata

    public var lastfmClient: LastfmClient? {
        credentials.hasAPIKeys ? LastfmClient(apiKey: credentials.apiKey, apiSecret: credentials.apiSecret) : nil
    }

    public var listenBrainzClient: ListenBrainzClient? {
        guard credentials.isListenBrainzLoggedIn,
              let baseURL = ListenBrainzClient.normalizedBaseURL(from: credentials.listenBrainzURL)
        else { return nil }
        return ListenBrainzClient(baseURL: baseURL, token: credentials.listenBrainzToken)
    }

    public var activeServices: Set<ScrobbleService> {
        var services: Set<ScrobbleService> = []
        if credentials.isLastfmLoggedIn { services.insert(.lastfm) }
        if credentials.isListenBrainzLoggedIn { services.insert(.listenBrainz) }
        return services
    }

    public var listenBrainzServerDisplayName: String {
        listenBrainzClient?.serverDisplayName ?? "ListenBrainz"
    }

    public var lastfmProfileURL: URL? {
        credentials.username.flatMap { URL(string: "https://www.last.fm/user/\($0)") }
    }

    public var listenBrainzProfileURL: URL? {
        guard let lb = listenBrainzClient, let user = credentials.listenBrainzUsername else { return nil }
        return lb.profileURL(username: user)
    }

    public var profileURL: URL? {
        lastfmProfileURL ?? listenBrainzProfileURL
    }

    public func lastfmLibraryURL(for date: Date) -> URL? {
        guard let user = credentials.username else { return nil }
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return URL(string: "https://www.last.fm/user/\(user)/library?from=\(f.string(from: date))&rangetype=1day")
    }

    // MARK: - Onboarding

    public func completeOnboarding() {
        hasCompletedOnboarding = true
        defaults.set(true, forKey: "hasCompletedOnboarding")
    }

    // MARK: - Corrections

    public func corrected(_ raw: Track) -> Track {
        ScrobbleStore.applyCorrection(to: raw, using: corrections)
    }

    public func saveCorrection(for original: Track, corrected: Track) {
        corrections[ScrobbleStore.correctionKey(for: original)] = corrected
        save()
    }

    // MARK: - Enqueue, Now Playing & Queue Flushing

    /// Loves (or unloves) a track on every connected service. Returns a message describing
    /// what went wrong, or `nil` when every service took it.
    public func setLoved(_ loved: Bool, track: Track) async -> String? {
        var problems: [String] = []
        var anySucceeded = false

        if let client = lastfmClient, let sessionKey = credentials.sessionKey {
            do {
                try await client.setLoved(loved, track: track, sessionKey: sessionKey)
                anySucceeded = true
            } catch {
                problems.append("Last.fm: \(error.localizedDescription)")
            }
        }
        if let client = listenBrainzClient {
            do {
                if let mbid = try await client.lookupRecordingMBID(artist: track.artist, title: track.title) {
                    try await client.submitFeedback(loved ? .love : .none, recordingMBID: mbid)
                    anySucceeded = true
                } else {
                    problems.append("ListenBrainz couldn't find this recording in MusicBrainz.")
                }
            } catch {
                problems.append("ListenBrainz: \(error.localizedDescription)")
            }
        }

        if anySucceeded {
            let key = Self.loveKey(for: track)
            if loved { lovedTrackKeys.insert(key) } else { lovedTrackKeys.remove(key) }
        }
        return problems.isEmpty ? nil : problems.joined(separator: "\n")
    }

    public func sendNowPlaying(_ track: Track) {
        if let client = lastfmClient, let sk = credentials.sessionKey {
            Task {
                do {
                    try await client.updateNowPlaying(track, sessionKey: sk)
                    lastfmStatus = ""
                    syncCombinedStatus()
                } catch {
                    handleLastfmError(error)
                }
            }
        }
        if let lb = listenBrainzClient {
            Task {
                do {
                    try await lb.updateNowPlaying(track)
                    listenBrainzStatus = ""
                    syncCombinedStatus()
                } catch {
                    handleListenBrainzError(error)
                }
            }
        }
    }

    /// Inserts a scrobble into history & offline queue, persists, and triggers a flush.
    @discardableResult
    public func enqueueScrobble(original: Track, scrobble: Scrobble) -> HistoryItem {
        let targets = activeServices
        let item = HistoryItem(original: original, scrobble: scrobble, status: .queued)
        history.insert(item, at: 0)
        if history.count > 100 { history.removeLast(history.count - 100) }
        queue.append(QueuedScrobble(
            id: item.id,
            scrobble: item.scrobble,
            services: targets.isEmpty ? nil : targets
        ))
        save()
        Task { await flushQueue() }
        return item
    }

    /// Enqueues a batch of scrobbles (used by iOS play-count scanning) and flushes once.
    @discardableResult
    public func enqueueBatch(_ entries: [(original: Track, scrobble: Scrobble)]) async -> [HistoryItem] {
        guard !entries.isEmpty else { return [] }
        let targets = activeServices
        var created: [HistoryItem] = []

        // Insert oldest-first so newest ends up at index 0 of history.
        for entry in entries.sorted(by: { $0.scrobble.timestamp < $1.scrobble.timestamp }) {
            let item = HistoryItem(original: entry.original, scrobble: entry.scrobble, status: .queued)
            history.insert(item, at: 0)
            queue.append(QueuedScrobble(
                id: item.id,
                scrobble: item.scrobble,
                services: targets.isEmpty ? nil : targets
            ))
            created.append(item)
        }
        if history.count > 100 { history.removeLast(history.count - 100) }
        save()
        await flushQueue()
        return created
    }

    public func flushQueue() async {
        guard !flushing, !queue.isEmpty, !activeServices.isEmpty else { return }
        flushing = true
        defer { flushing = false }

        var assignedAny = false
        for i in queue.indices {
            if queue[i].services == nil || queue[i].services?.isEmpty == true {
                queue[i].services = activeServices
                assignedAny = true
            }
        }
        if assignedAny { save() }

        if let client = lastfmClient, let sk = credentials.sessionKey {
            await flushLastfm(client: client, sessionKey: sk)
        }
        if let lb = listenBrainzClient {
            await flushListenBrainz(client: lb)
        }
    }

    private func flushLastfm(client: LastfmClient, sessionKey: String) async {
        while true {
            let batch = Array(queue.filter { $0.services?.contains(.lastfm) == true }.prefix(50))
            guard !batch.isEmpty else { break }

            do {
                let accepted = try await client.scrobble(batch.map(\.scrobble), sessionKey: sessionKey)
                for (q, ok) in zip(batch, accepted) {
                    if ok { recordDelivery(.lastfm, for: q.id) }
                    completeService(.lastfm, for: q.id, outcome: ok ? .sent : .ignored)
                }
                lastfmStatus = ""
                syncCombinedStatus()
                save()
            } catch {
                let lfmError = error as? LastfmError
                let keepQueued = (lfmError?.isTransient ?? true) || (lfmError?.isInvalidSession == true)
                if !keepQueued {
                    for q in batch { completeService(.lastfm, for: q.id, outcome: .rejected) }
                    save()
                }
                handleLastfmError(error)
                if keepQueued { break }
            }
        }
    }

    private func flushListenBrainz(client: ListenBrainzClient) async {
        var sentBatches = 0
        while true {
            let batch = Array(queue.filter { $0.services?.contains(.listenBrainz) == true }.prefix(50))
            guard !batch.isEmpty else { break }

            if sentBatches > 0 {
                try? await Task.sleep(nanoseconds: 1_100_000_000)
            }
            do {
                try await client.scrobble(batch.map(\.scrobble))
                sentBatches += 1
                for q in batch {
                    recordDelivery(.listenBrainz, for: q.id)
                    completeService(.listenBrainz, for: q.id, outcome: .sent)
                }
                listenBrainzStatus = ""
                syncCombinedStatus()
                save()
            } catch {
                let lbError = error as? ListenBrainzError
                let keepQueued = (lbError?.isTransient ?? true) || (lbError?.isInvalidToken == true)
                if !keepQueued {
                    for q in batch { completeService(.listenBrainz, for: q.id, outcome: .rejected) }
                    save()
                }
                handleListenBrainzError(error)
                if keepQueued { break }
            }
        }
    }

    private func setStatus(_ status: HistoryItem.Status, for id: UUID) {
        if let i = history.firstIndex(where: { $0.id == id }) {
            history[i].status = status
        }
    }

    private func recordDelivery(_ service: ScrobbleService, for id: UUID) {
        guard let i = history.firstIndex(where: { $0.id == id }) else { return }
        var delivered = history[i].deliveredTo ?? []
        delivered.insert(service)
        history[i].deliveredTo = delivered
    }

    private func completeService(_ service: ScrobbleService, for id: UUID, outcome: HistoryItem.Status) {
        guard let i = queue.firstIndex(where: { $0.id == id }) else { return }
        if outcome == .sent { queue[i].hadSuccess = true }
        var remaining = queue[i].services ?? []
        remaining.remove(service)
        queue[i].services = remaining

        if remaining.isEmpty {
            let finalStatus: HistoryItem.Status = (queue[i].hadSuccess == true) ? .sent : outcome
            setStatus(finalStatus, for: id)
            queue.remove(at: i)
        }
    }

    private func dropQueuedService(_ service: ScrobbleService) {
        var removedAny = false
        for i in queue.indices.reversed() {
            guard var remaining = queue[i].services, remaining.contains(service) else { continue }
            remaining.remove(service)
            removedAny = true
            if remaining.isEmpty {
                let id = queue[i].id
                if queue[i].hadSuccess == true { setStatus(.sent, for: id) }
                queue.remove(at: i)
            } else {
                queue[i].services = remaining
            }
        }
        if removedAny { save() }
    }

    // MARK: - Editing History

    /// Updates a historical item (queued, sent, or previously rejected). Returns any profile/library
    /// URLs the platform UI should open if a sent scrobble was resent with corrections.
    public func editHistoryItem(
        id: UUID,
        artist: String,
        title: String,
        album: String,
        albumArtist: String,
        remember: Bool
    ) async -> [URL] {
        guard let i = history.firstIndex(where: { $0.id == id }) else { return [] }

        var fixed = history[i].scrobble.track
        fixed.artist = artist.trimmingCharacters(in: .whitespaces)
        fixed.title = title.trimmingCharacters(in: .whitespaces)
        fixed.album = album.trimmingCharacters(in: .whitespaces)
        fixed.albumArtist = albumArtist.trimmingCharacters(in: .whitespaces)

        if remember {
            corrections[ScrobbleStore.correctionKey(for: history[i].original)] = fixed
        }

        let wasSent = [.sent, .resent].contains(history[i].status)
        history[i].scrobble.track = fixed

        if let q = queue.firstIndex(where: { $0.id == id }) {
            queue[q].scrobble.track = fixed
            save()
            return []
        } else if wasSent {
            save()
            return await resend(history[i])
        } else {
            let targets = activeServices
            history[i].status = .queued
            queue.append(QueuedScrobble(
                id: id,
                scrobble: history[i].scrobble,
                services: targets.isEmpty ? nil : targets
            ))
            save()
            await flushQueue()
            return []
        }
    }

    private func resend(_ item: HistoryItem) async -> [URL] {
        let targets: Set<ScrobbleService>
        if let delivered = item.deliveredTo, !delivered.isEmpty {
            let intersection = delivered.intersection(activeServices)
            targets = intersection.isEmpty ? activeServices : intersection
        } else {
            targets = activeServices
        }

        guard !targets.isEmpty else {
            status = "Connect an account to send the corrected scrobble"
            return []
        }

        var anySent = false
        var openedURLs: [URL] = []

        if targets.contains(.lastfm), let client = lastfmClient, let sk = credentials.sessionKey {
            do {
                let ok = try await client.scrobble([item.scrobble], sessionKey: sk).first ?? false
                if ok {
                    anySent = true
                    recordDelivery(.lastfm, for: item.id)
                    if let url = lastfmLibraryURL(for: item.date) { openedURLs.append(url) }
                } else {
                    lastfmStatus = "Last.fm ignored the correction (scrobbles older than 14 days can't be resent)"
                }
            } catch {
                handleLastfmError(error)
            }
        }

        if targets.contains(.listenBrainz), let lb = listenBrainzClient {
            do {
                try await lb.scrobble([item.scrobble])
                anySent = true
                recordDelivery(.listenBrainz, for: item.id)
                if let url = listenBrainzProfileURL { openedURLs.append(url) }
            } catch {
                handleListenBrainzError(error)
            }
        }

        if anySent {
            setStatus(.resent, for: item.id)
            save()
            status = "Correction sent — delete the old scrobble on the page that just opened"
            return openedURLs
        } else {
            syncCombinedStatus()
            return []
        }
    }

    // MARK: - Auth — Last.fm

    public func saveAPIKeys(key: String, secret: String) {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = secret.trimmingCharacters(in: .whitespacesAndNewlines)
        if key != credentials.apiKey || secret != credentials.apiSecret {
            credentials.apiKey = key
            credentials.apiSecret = secret
            credentials.sessionKey = nil
            credentials.username = nil
            pendingToken = nil
            Keychain.save(credentials)
            onLastfmCredentialsChanged?()
        }
    }

    /// Requests a Last.fm auth token and returns the browser approval URL for the platform UI to open.
    public func beginLastfmLogin() async -> URL? {
        guard let client = lastfmClient else {
            lastfmStatus = "Enter your API key and secret first"
            syncCombinedStatus()
            return nil
        }
        do {
            let token = try await client.getToken()
            guard let url = client.authURL(token: token) else {
                lastfmStatus = "Could not build Last.fm login URL"
                syncCombinedStatus()
                return nil
            }
            pendingToken = token
            lastfmStatus = "Approve access in your browser, then tap Finish Login"
            syncCombinedStatus()
            return url
        } catch {
            handleLastfmError(error)
            return nil
        }
    }

    public func cancelLastfmLogin() {
        pendingToken = nil
        lastfmStatus = ""
        syncCombinedStatus()
    }

    @discardableResult
    public func finishLastfmLogin() async -> Bool {
        guard let client = lastfmClient, let token = pendingToken else { return false }
        do {
            let session = try await client.getSession(token: token)
            credentials.sessionKey = session.key
            credentials.username = session.name
            Keychain.save(credentials)
            pendingToken = nil
            lastfmStatus = ""
            syncCombinedStatus()
            onLastfmCredentialsChanged?()
            await flushQueue()
            return true
        } catch {
            handleLastfmError(error)
            return false
        }
    }

    public func logoutLastfm() {
        credentials.sessionKey = nil
        credentials.username = nil
        pendingToken = nil
        dropQueuedService(.lastfm)
        Keychain.save(credentials)
        lastfmStatus = ""
        syncCombinedStatus()
        onLastfmCredentialsChanged?()
    }

    // MARK: - Auth — ListenBrainz

    @discardableResult
    public func connectListenBrainz(token: String, serverURL: String) async -> Bool {
        let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedToken.isEmpty else {
            listenBrainzStatus = "Enter your ListenBrainz user token"
            syncCombinedStatus()
            return false
        }
        guard let baseURL = ListenBrainzClient.normalizedBaseURL(from: trimmedURL) else {
            listenBrainzStatus = "Enter a valid http:// or https:// server URL"
            syncCombinedStatus()
            return false
        }

        let lb = ListenBrainzClient(baseURL: baseURL, token: trimmedToken)
        do {
            let username = try await lb.validateToken()
            credentials.listenBrainzToken = trimmedToken
            credentials.listenBrainzUsername = username
            credentials.listenBrainzURL = lb.isOfficialServer ? "" : baseURL.absoluteString
            Keychain.save(credentials)
            listenBrainzStatus = ""
            syncCombinedStatus()
            await flushQueue()
            return true
        } catch {
            handleListenBrainzError(error)
            return false
        }
    }

    public func disconnectListenBrainz() {
        credentials.listenBrainzToken = ""
        credentials.listenBrainzUsername = nil
        dropQueuedService(.listenBrainz)
        Keychain.save(credentials)
        listenBrainzStatus = ""
        syncCombinedStatus()
    }

    // MARK: - Errors & Persistence

    private func handleLastfmError(_ error: Error) {
        if let e = error as? LastfmError, e.isInvalidSession {
            credentials.sessionKey = nil
            credentials.username = nil
            Keychain.save(credentials)
            lastfmStatus = "Last.fm session expired — please log in again"
        } else {
            lastfmStatus = error.localizedDescription
        }
        syncCombinedStatus()
    }

    private func handleListenBrainzError(_ error: Error) {
        if let e = error as? ListenBrainzError, e.isInvalidToken {
            credentials.listenBrainzUsername = nil
            Keychain.save(credentials)
            listenBrainzStatus = "ListenBrainz token was rejected — please reconnect"
        } else {
            listenBrainzStatus = error.localizedDescription
        }
        syncCombinedStatus()
    }

    private func syncCombinedStatus() {
        let messages = [listenBrainzStatus, lastfmStatus].filter { !$0.isEmpty }
        status = messages.joined(separator: " • ")
    }

    private func save() {
        store.save(queue, filename: ScrobbleStore.queueFile)
        store.save(history, filename: ScrobbleStore.historyFile)
        store.save(corrections, filename: ScrobbleStore.correctionsFile)
    }
}
