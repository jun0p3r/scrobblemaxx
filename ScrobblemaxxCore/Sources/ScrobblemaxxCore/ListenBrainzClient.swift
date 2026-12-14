import Foundation

public enum ListenBrainzError: Error, LocalizedError, Sendable {
    case invalidURL
    case invalidToken(message: String?)
    case rateLimited(retryAfter: TimeInterval?)
    case http(status: Int, message: String)
    case badResponse
    /// The server answered with a web page (a browser check, maintenance notice, or proxy
    /// error) instead of API data.
    case serviceUnavailable(status: Int)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid ListenBrainz server URL"
        case .invalidToken(let message):
            return message.map { "ListenBrainz: \($0)" } ?? "Invalid ListenBrainz user token"
        case .rateLimited(let retryAfter):
            if let seconds = retryAfter {
                return "ListenBrainz rate limit reached (retry in \(Int(ceil(seconds)))s)"
            }
            return "ListenBrainz rate limit reached"
        case .http(let status, let message):
            return message.isEmpty
                ? "ListenBrainz HTTP error \(status)"
                : "ListenBrainz error \(status): \(message)"
        case .badResponse:
            return "Unexpected response from ListenBrainz"
        case .serviceUnavailable:
            return "ListenBrainz is temporarily unavailable. Try again in a few minutes."
        }
    }

    /// Errors worth retrying later (rate limit, server offline, temporary errors).
    public var isTransient: Bool {
        switch self {
        case .rateLimited, .badResponse, .serviceUnavailable:
            return true
        case .http(let status, _):
            return status >= 500 || status == 408
        case .invalidURL, .invalidToken:
            return false
        }
    }

    public var isInvalidToken: Bool {
        if case .invalidToken = self { return true }
        return false
    }
}

/// Client for ListenBrainz (https://api.listenbrainz.org) and compatible self-hosted servers
/// such as Maloja or Koito using `/1/validate-token` and `/1/submit-listens`.
public struct ListenBrainzClient: Sendable {
    public let baseURL: URL
    public let token: String

    public static let defaultEndpointString = "https://api.listenbrainz.org"
    public static let tokenSettingsURL = URL(string: "https://listenbrainz.org/settings/")

    /// ListenBrainz requires a descriptive User-Agent identifying the client and contact URL.
    static let userAgent = "Scrobblemaxx/1.0 ( https://github.com/jun0p3r/scrobblemaxx )"
    private static let clientVersion = "1.0"

    public static var defaultEndpoint: URL {
        guard let url = URL(string: defaultEndpointString) else {
            preconditionFailure("Invalid default ListenBrainz endpoint")
        }
        return url
    }

    public init(baseURL: URL, token: String) {
        self.baseURL = baseURL
        self.token = token
    }

    /// Normalizes a user-entered server URL so common variants work seamlessly:
    /// - empty string -> `https://api.listenbrainz.org`
    /// - `https://host/apis/listenbrainz`
    /// - `https://host/apis/listenbrainz/1/`
    /// - `https://host/apis/listenbrainz/1/submit-listens`
    public static func normalizedBaseURL(from raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return defaultEndpoint }

        guard var comps = URLComponents(string: trimmed),
              let scheme = comps.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = comps.host, !host.isEmpty
        else { return nil }

        comps.query = nil
        comps.fragment = nil

        var path = comps.path
        while path.hasSuffix("/") { path.removeLast() }
        for suffix in ["/submit-listens", "/validate-token"] {
            if path.lowercased().hasSuffix(suffix) {
                path.removeLast(suffix.count)
                while path.hasSuffix("/") { path.removeLast() }
            }
        }
        if path.hasSuffix("/1") {
            path.removeLast(2)
            while path.hasSuffix("/") { path.removeLast() }
        }
        comps.path = path
        return comps.url
    }

    public var isOfficialServer: Bool {
        let host = baseURL.host?.lowercased() ?? ""
        return host == "api.listenbrainz.org" || host == "listenbrainz.org"
    }

    /// Short display label for the server (e.g. "ListenBrainz" or custom hostname).
    public var serverDisplayName: String {
        isOfficialServer ? "ListenBrainz" : (baseURL.host ?? "ListenBrainz")
    }

    /// Opens the user's ListenBrainz profile, or the web root for a self-hosted server.
    public func profileURL(username: String) -> URL? {
        if isOfficialServer {
            var allowed = CharacterSet.urlPathAllowed
            allowed.remove(charactersIn: "/")
            let encoded = username.addingPercentEncoding(withAllowedCharacters: allowed) ?? username
            return URL(string: "https://listenbrainz.org/user/\(encoded)/")
        }
        guard var comps = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return baseURL
        }
        // Strip common self-hosted API subpaths (e.g. Maloja's `/apis/listenbrainz`) to open the UI.
        let lowerPath = comps.path.lowercased()
        for marker in ["/apis/", "/api/"] {
            if let range = lowerPath.range(of: marker) {
                let prefixEnd = comps.path.index(
                    comps.path.startIndex,
                    offsetBy: lowerPath.distance(from: lowerPath.startIndex, to: range.lowerBound)
                )
                comps.path = String(comps.path[..<prefixEnd])
                break
            }
        }
        return comps.url ?? baseURL
    }

    private func endpointURL(_ pathComponent: String) throws -> URL {
        guard var comps = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw ListenBrainzError.invalidURL
        }
        var basePath = comps.path
        while basePath.hasSuffix("/") { basePath.removeLast() }
        comps.path = basePath + pathComponent
        guard let url = comps.url else { throw ListenBrainzError.invalidURL }
        return url
    }

    func makeRequest(path: String, method: String, body: Data? = nil) throws -> URLRequest {
        var request = URLRequest(url: try endpointURL(path))
        request.httpMethod = method
        request.setValue("Token \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        request.timeoutInterval = 20
        return request
    }

    func perform(_ request: URLRequest) async throws -> [String: Any] {
        guard let json = try await performJSON(request) as? [String: Any] else {
            throw ListenBrainzError.badResponse
        }
        return json
    }

    /// Sends a request and returns the decoded JSON, or `nil` for `204 No Content`
    /// (ListenBrainz's answer when stats haven't been calculated yet).
    func performJSON(_ request: URLRequest) async throws -> Any? {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ListenBrainzError.badResponse
        }

        let json = try? JSONSerialization.jsonObject(with: data)
        if json == nil, Self.isWebPage(http, data: data) {
            throw ListenBrainzError.serviceUnavailable(status: http.statusCode)
        }
        let object = json as? [String: Any]
        let serverMessage = (object?["error"] as? String) ?? (object?["message"] as? String) ?? ""

        switch http.statusCode {
        case 204:
            return nil
        case 200..<300:
            guard let json else { throw ListenBrainzError.badResponse }
            return json
        case 401:
            throw ListenBrainzError.invalidToken(message: serverMessage.isEmpty ? nil : serverMessage)
        case 429:
            let reset = http.value(forHTTPHeaderField: "X-RateLimit-Reset-In")
                .flatMap(TimeInterval.init)
            throw ListenBrainzError.rateLimited(retryAfter: reset)
        default:
            throw ListenBrainzError.http(status: http.statusCode, message: serverMessage)
        }
    }

    /// True when a response is HTML rather than JSON, judged by its content type or its first
    /// characters. Used to tell "the service is in the way" apart from malformed data.
    public static func isWebPage(_ response: HTTPURLResponse, data: Data) -> Bool {
        if let type = response.value(forHTTPHeaderField: "Content-Type")?.lowercased(), type.contains("text/html") {
            return true
        }
        let start = String(decoding: data.prefix(64), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return start.hasPrefix("<!doctype html") || start.hasPrefix("<html")
    }

    func makeRequest(path: String, method: String, query: [URLQueryItem]) throws -> URLRequest {
        var request = try makeRequest(path: path, method: method)
        guard let url = request.url, var comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw ListenBrainzError.invalidURL
        }
        comps.queryItems = query.isEmpty ? nil : query
        guard let withQuery = comps.url else { throw ListenBrainzError.invalidURL }
        request.url = withQuery
        return request
    }

    static func pathEscaped(_ component: String) -> String {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/")
        return component.addingPercentEncoding(withAllowedCharacters: allowed) ?? component
    }

    // MARK: Auth

    /// Validates the user token via `GET /1/validate-token` and returns the associated username.
    public func validateToken() async throws -> String {
        let request = try makeRequest(path: "/1/validate-token", method: "GET")
        let json = try await perform(request)

        guard let valid = json["valid"] as? Bool else {
            throw ListenBrainzError.badResponse
        }
        guard valid else {
            let message = (json["message"] as? String) ?? (json["error"] as? String)
            throw ListenBrainzError.invalidToken(message: message)
        }
        if let name = json["user_name"] as? String, !name.isEmpty {
            return name
        }
        return serverDisplayName
    }

    // MARK: Scrobbling

    public func updateNowPlaying(_ track: Track) async throws {
        let payload: [String: Any] = [
            "listen_type": "playing_now",
            "payload": [
                ["track_metadata": trackMetadata(for: track)]
            ],
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let request = try makeRequest(path: "/1/submit-listens", method: "POST", body: body)
        _ = try await perform(request)
    }

    /// Submits up to 50 listens in one request (`single` for 1 item, `import` for batches).
    public func scrobble(_ items: [Scrobble]) async throws {
        let items = Array(items.prefix(50))
        guard !items.isEmpty else { return }

        let listenType = items.count == 1 ? "single" : "import"
        let entries: [[String: Any]] = items.map { item in
            [
                "listened_at": item.timestamp,
                "track_metadata": trackMetadata(for: item.track),
            ]
        }
        let payload: [String: Any] = [
            "listen_type": listenType,
            "payload": entries,
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let request = try makeRequest(path: "/1/submit-listens", method: "POST", body: body)
        _ = try await perform(request)
    }

    private func trackMetadata(for track: Track) -> [String: Any] {
        var additionalInfo: [String: Any] = [
            "media_player": "Apple Music",
            "submission_client": "Scrobblemaxx",
            "submission_client_version": Self.clientVersion,
        ]
        if track.duration > 0 {
            additionalInfo["duration_ms"] = Int((track.duration * 1000).rounded())
        }

        var metadata: [String: Any] = [
            "artist_name": track.artist,
            "track_name": track.title,
            "additional_info": additionalInfo,
        ]
        if let album = track.album, !album.isEmpty {
            metadata["release_name"] = album
        }
        return metadata
    }
}
