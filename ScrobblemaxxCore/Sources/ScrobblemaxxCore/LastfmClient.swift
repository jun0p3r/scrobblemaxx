import CryptoKit
import Foundation

public enum LastfmError: Error, LocalizedError, Sendable {
    case api(code: Int, message: String)
    case badResponse

    public var errorDescription: String? {
        switch self {
        case .api(let code, let message): return "Last.fm error \(code): \(message)"
        case .badResponse: return "Unexpected response from Last.fm"
        }
    }

    /// Errors worth retrying later (service offline / temporarily unavailable / rate limit).
    public var isTransient: Bool {
        if case .api(let code, _) = self { return [8, 11, 16, 29].contains(code) }
        return true
    }

    public var isInvalidSession: Bool {
        if case .api(let code, _) = self { return code == 9 }
        return false
    }

    /// Last.fm error 33 indicates an endpoint that requires Last.fm Pro (Dec 2026 API policy).
    public var isProRequired: Bool {
        if case .api(let code, _) = self { return code == 33 }
        return false
    }
}

public struct LastfmClient: Sendable {
    public let apiKey: String
    public let apiSecret: String

    private static let endpointString = "https://ws.audioscrobbler.com/2.0/"
    public static let apiAccountURL = URL(string: "https://www.last.fm/api/account/create")

    private static var endpoint: URL {
        guard let url = URL(string: endpointString) else {
            preconditionFailure("Invalid Last.fm endpoint URL")
        }
        return url
    }

    public init(apiKey: String, apiSecret: String) {
        self.apiKey = apiKey
        self.apiSecret = apiSecret
    }

    /// api_sig = md5(concatenated sorted "keyvalue" pairs + secret). `format` and `callback` are excluded.
    public static func signature(for params: [String: String], secret: String) -> String {
        let base = params
            .filter { $0.key != "format" && $0.key != "callback" }
            .sorted { $0.key < $1.key }
            .map { $0.key + $0.value }
            .joined() + secret
        return Insecure.MD5.hash(data: Data(base.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func call(_ method: String, _ params: [String: String], sessionKey: String? = nil, post: Bool = true) async throws -> [String: Any] {
        var all = params
        all["method"] = method
        all["api_key"] = apiKey
        if let sessionKey { all["sk"] = sessionKey }
        all["api_sig"] = Self.signature(for: all, secret: apiSecret)
        all["format"] = "json"

        var request: URLRequest
        if post {
            request = URLRequest(url: Self.endpoint)
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            var allowed = CharacterSet.alphanumerics
            allowed.insert(charactersIn: "-._~")
            let body = all.map { k, v in
                "\(k)=\(v.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")"
            }.joined(separator: "&")
            request.httpBody = Data(body.utf8)
        } else {
            guard var getComps = URLComponents(url: Self.endpoint, resolvingAgainstBaseURL: false) else {
                throw LastfmError.badResponse
            }
            getComps.queryItems = all.map { URLQueryItem(name: $0.key, value: $0.value) }
            guard let url = getComps.url else { throw LastfmError.badResponse }
            request = URLRequest(url: url)
        }
        request.setValue("Scrobblemaxx/1.0 (Apple)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LastfmError.badResponse
        }
        if let code = json["error"] as? Int {
            throw LastfmError.api(code: code, message: json["message"] as? String ?? "")
        }
        return json
    }

    // MARK: Auth (desktop / browser token flow)

    public func getToken() async throws -> String {
        let json = try await call("auth.getToken", [:], post: false)
        guard let token = json["token"] as? String else { throw LastfmError.badResponse }
        return token
    }

    public func authURL(token: String) -> URL? {
        var comps = URLComponents(string: "https://www.last.fm/api/auth/")
        comps?.queryItems = [
            URLQueryItem(name: "api_key", value: apiKey),
            URLQueryItem(name: "token", value: token),
        ]
        return comps?.url
    }

    public func getSession(token: String) async throws -> (key: String, name: String) {
        let json = try await call("auth.getSession", ["token": token], post: false)
        guard let session = json["session"] as? [String: Any],
              let key = session["key"] as? String,
              let name = session["name"] as? String
        else { throw LastfmError.badResponse }
        return (key, name)
    }

    // MARK: Scrobbling

    public func updateNowPlaying(_ track: Track, sessionKey: String) async throws {
        var params = ["artist": track.artist, "track": track.title]
        if let album = track.album, !album.isEmpty { params["album"] = album }
        if let aa = track.albumArtist, !aa.isEmpty { params["albumArtist"] = aa }
        if track.duration > 0 { params["duration"] = String(Int(track.duration)) }
        _ = try await call("track.updateNowPlaying", params, sessionKey: sessionKey)
    }

    /// Loves or unloves a track on the user's Last.fm profile.
    public func setLoved(_ loved: Bool, track: Track, sessionKey: String) async throws {
        let params = ["artist": track.artist, "track": track.title]
        _ = try await call(loved ? "track.love" : "track.unlove", params, sessionKey: sessionKey)
    }

    /// Scrobbles up to 50 tracks in one request. Returns, per item, whether Last.fm accepted it
    /// (it silently ignores e.g. timestamps older than 14 days).
    @discardableResult
    public func scrobble(_ items: [Scrobble], sessionKey: String) async throws -> [Bool] {
        let items = Array(items.prefix(50))
        var params: [String: String] = [:]
        for (i, item) in items.enumerated() {
            params["artist[\(i)]"] = item.track.artist
            params["track[\(i)]"] = item.track.title
            params["timestamp[\(i)]"] = String(item.timestamp)
            if let album = item.track.album, !album.isEmpty { params["album[\(i)]"] = album }
            if let aa = item.track.albumArtist, !aa.isEmpty { params["albumArtist[\(i)]"] = aa }
            if item.track.duration > 0 { params["duration[\(i)]"] = String(Int(item.track.duration)) }
        }
        let json = try await call("track.scrobble", params, sessionKey: sessionKey)

        // "scrobble" is an array for batches but a single object for one item.
        let scrobbles = json["scrobbles"] as? [String: Any]
        let raw = scrobbles?["scrobble"]
        let entries = (raw as? [[String: Any]]) ?? (raw as? [String: Any]).map { [$0] } ?? []
        guard entries.count == items.count else { return items.map { _ in true } }
        return entries.map { entry in
            let ignored = entry["ignoredMessage"] as? [String: Any]
            let code = ignored?["code"].map { "\($0)" } ?? "0"
            return code == "0"
        }
    }

    // MARK: Metadata

    public func userImageURL(user: String) async throws -> URL? {
        let json = try await call("user.getInfo", ["user": user], post: false)
        guard let images = (json["user"] as? [String: Any])?["image"] as? [[String: Any]] else { return nil }
        let preferred = images.first { $0["size"] as? String == "large" } ?? images.last
        guard let s = preferred?["#text"] as? String, !s.isEmpty else { return nil }
        return URL(string: s)
    }

    public func albumImageURL(artist: String, album: String) async throws -> URL? {
        let json = try await call("album.getInfo", ["artist": artist, "album": album, "autocorrect": "1"], post: false)
        guard let images = (json["album"] as? [String: Any])?["image"] as? [[String: Any]] else { return nil }
        let preferred = images.first { $0["size"] as? String == "mega" }
            ?? images.first { $0["size"] as? String == "extralarge" }
        guard let urlString = preferred?["#text"] as? String, !urlString.isEmpty,
              !urlString.contains("2a96cbd8b46e442fc41c2b86b821562f") // Last.fm's grey star placeholder
        else { return nil }
        return URL(string: urlString)
    }
}
