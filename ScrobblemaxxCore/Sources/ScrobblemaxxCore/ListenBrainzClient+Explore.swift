import Foundation

/// Stats, taste, playlists, social, and explore endpoints used by the Listens browser pages.
extension ListenBrainzClient {
    // MARK: Stats

    public func topArtists(username: String, range: StatsRange, count: Int = 25) async throws -> [TopArtist] {
        try await fetch([TopArtist].self, path: "/1/stats/user/\(Self.pathEscaped(username))/artists",
                        query: ["range": range.rawValue, "count": "\(count)"], at: ["payload", "artists"]) ?? []
    }

    public func topRecordings(username: String, range: StatsRange, count: Int = 25) async throws -> [TopRecording] {
        try await fetch([TopRecording].self, path: "/1/stats/user/\(Self.pathEscaped(username))/recordings",
                        query: ["range": range.rawValue, "count": "\(count)"], at: ["payload", "recordings"]) ?? []
    }

    public func topReleaseGroups(username: String, range: StatsRange, count: Int = 25) async throws -> [TopReleaseGroup] {
        try await fetch([TopReleaseGroup].self, path: "/1/stats/user/\(Self.pathEscaped(username))/release-groups",
                        query: ["range": range.rawValue, "count": "\(count)"], at: ["payload", "release_groups"]) ?? []
    }

    /// Listens per period for `range`, limited to the range itself (the server also sends the one before).
    public func listeningActivity(username: String, range: StatsRange) async throws -> [ListeningActivity] {
        let items = try await fetch([ListeningActivity].self, path: "/1/stats/user/\(Self.pathEscaped(username))/listening-activity",
                                    query: ["range": range.rawValue], at: ["payload", "listening_activity"]) ?? []
        return ListeningActivity.currentPeriod(of: items, range: range)
    }

    public func yearInMusic(username: String, year: Int) async throws -> YearInMusic? {
        try await fetch(YearInMusic.self, path: "/1/stats/user/\(Self.pathEscaped(username))/year-in-music/\(year)",
                        at: ["payload", "data"])
    }

    // MARK: Taste

    /// Loved (`.love`) or hated (`.hate`) recordings, newest first, with track details.
    public func recordingFeedback(username: String, score: ListenFeedback, count: Int = 100) async throws -> [RecordingFeedback] {
        try await fetch([RecordingFeedback].self, path: "/1/feedback/user/\(Self.pathEscaped(username))/get-feedback",
                        query: ["score": "\(score.rawValue)", "metadata": "true", "count": "\(count)"],
                        at: ["feedback"]) ?? []
    }

    // MARK: Playlists

    /// The user's own playlists, or with `createdFor` the ones ListenBrainz generated for them.
    public func playlists(username: String, createdFor: Bool, count: Int = 100) async throws -> [Playlist] {
        let suffix = createdFor ? "/playlists/createdfor" : "/playlists"
        return try await fetch([[String: Playlist]].self, path: "/1/user/\(Self.pathEscaped(username))\(suffix)",
                               query: ["count": "\(count)"], at: ["playlists"])?
            .compactMap { $0["playlist"] } ?? []
    }

    /// A playlist with its tracks.
    public func playlist(mbid: String) async throws -> Playlist? {
        try await fetch(Playlist.self, path: "/1/playlist/\(Self.pathEscaped(mbid))", at: ["playlist"])
    }

    // MARK: Social

    /// The user's feed. Requires the token to belong to `username`.
    public func feedEvents(username: String, count: Int = 50) async throws -> [FeedEvent] {
        try await fetch([FeedEvent].self, path: "/1/user/\(Self.pathEscaped(username))/feed/events",
                        query: ["count": "\(count)"], at: ["payload", "events"]) ?? []
    }

    public func following(username: String) async throws -> [String] {
        try await fetch([String].self, path: "/1/user/\(Self.pathEscaped(username))/following", at: ["following"]) ?? []
    }

    public func followers(username: String) async throws -> [String] {
        try await fetch([String].self, path: "/1/user/\(Self.pathEscaped(username))/followers", at: ["followers"]) ?? []
    }

    public func similarUsers(username: String) async throws -> [SimilarUser] {
        try await fetch([SimilarUser].self, path: "/1/user/\(Self.pathEscaped(username))/similar-users",
                        at: ["payload"]) ?? []
    }

    // MARK: Explore

    /// Releases from the last `days` days (1–90), newest first. Upcoming releases are left out.
    public func freshReleases(days: Int) async throws -> [FreshRelease] {
        let releases = try await fetch([FreshRelease].self, path: "/1/explore/fresh-releases/",
                                       query: ["days": "\(min(max(days, 1), 90))", "sort": "release_date",
                                               "past": "true", "future": "false"],
                                       at: ["payload", "releases"]) ?? []
        return releases.sorted { $0.releaseDate > $1.releaseDate }
    }

    /// Releases whose cover art is closest to `hex` ("ff0000", no "#").
    public func releases(matchingColor hex: String, count: Int = 50) async throws -> [ColorRelease] {
        try await fetch([ColorRelease].self, path: "/1/explore/color/\(Self.pathEscaped(hex))",
                        query: ["count": "\(count)"], at: ["payload", "releases"]) ?? []
    }

    /// Artists similar to `artistMBID`, from the public ListenBrainz Labs API (independent of
    /// the configured server, since self-hosted servers don't provide it).
    public static func similarArtists(to artistMBID: String) async throws -> [SimilarArtist] {
        var comps = URLComponents(string: "https://labs.api.listenbrainz.org/similar-artists/json")
        comps?.queryItems = [
            URLQueryItem(name: "artist_mbids", value: artistMBID),
            URLQueryItem(name: "algorithm", value: "session_based_days_7500_session_300_contribution_5_threshold_10_limit_100_filter_True_skip_30"),
        ]
        guard let url = comps?.url else { throw ListenBrainzError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ListenBrainzError.badResponse }
        if isWebPage(http, data: data) { throw ListenBrainzError.serviceUnavailable(status: http.statusCode) }
        guard (200..<300).contains(http.statusCode) else { throw ListenBrainzError.badResponse }
        let artists = try decoder.decode([SimilarArtist].self, from: data)
        return artists.filter { $0.artistMbid != artistMBID }
    }

    // MARK: Decoding

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }

    /// GETs `path` and decodes the JSON found at `keys`. Returns `nil` when the server answers
    /// 204 (stats not calculated yet) or the keys are missing.
    func fetch<T: Decodable>(
        _ type: T.Type,
        path: String,
        query: [String: String] = [:],
        at keys: [String]
    ) async throws -> T? {
        let items = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        let request = try makeRequest(path: path, method: "GET", query: items)
        guard var node = try await performJSON(request) else { return nil }
        for key in keys {
            guard let next = (node as? [String: Any])?[key], !(next is NSNull) else { return nil }
            node = next
        }
        let data = try JSONSerialization.data(withJSONObject: node)
        return try Self.decoder.decode(T.self, from: data)
    }
}
