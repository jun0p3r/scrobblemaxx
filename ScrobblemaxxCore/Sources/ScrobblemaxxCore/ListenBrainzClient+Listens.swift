import Foundation

extension ListenBrainzClient {
    /// Fetches a page of the user's listens, newest first, strictly older than `before` (unix seconds).
    public func listens(username: String, before: Int? = nil, count: Int = 100) async throws -> [RemoteListen] {
        var query = [URLQueryItem(name: "count", value: String(min(max(count, 1), 1000)))]
        if let before { query.append(URLQueryItem(name: "max_ts", value: String(before))) }
        let request = try makeRequest(path: "/1/user/\(Self.pathEscaped(username))/listens", method: "GET", query: query)
        let json = try await perform(request)
        guard let payload = json["payload"] as? [String: Any],
              let listens = payload["listens"] as? [[String: Any]]
        else { throw ListenBrainzError.badResponse }
        return listens.compactMap(RemoteListen.init(json:))
    }

    /// Total number of listens the server holds for `username`.
    public func listenCount(username: String) async throws -> Int {
        let request = try makeRequest(path: "/1/user/\(Self.pathEscaped(username))/listen-count", method: "GET")
        let json = try await perform(request)
        guard let payload = json["payload"] as? [String: Any],
              let count = (payload["count"] as? NSNumber)?.intValue
        else { throw ListenBrainzError.badResponse }
        return count
    }

    /// Loves, hates, or clears feedback for a recording.
    public func submitFeedback(_ feedback: ListenFeedback, recordingMSID: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: [
            "recording_msid": recordingMSID,
            "score": feedback.rawValue,
        ])
        let request = try makeRequest(path: "/1/feedback/recording-feedback", method: "POST", body: body)
        _ = try await perform(request)
    }

    /// Looks up the user's existing feedback for a set of recordings.
    public func feedback(username: String, recordingMSIDs: [String]) async throws -> [String: ListenFeedback] {
        guard !recordingMSIDs.isEmpty else { return [:] }
        let request = try makeRequest(
            path: "/1/feedback/user/\(Self.pathEscaped(username))/get-feedback-for-recordings",
            method: "GET",
            query: [URLQueryItem(name: "recording_msids", value: recordingMSIDs.joined(separator: ","))]
        )
        let json = try await perform(request)
        let items = json["feedback"] as? [[String: Any]] ?? []
        var result: [String: ListenFeedback] = [:]
        for item in items {
            guard let msid = item["recording_msid"] as? String,
                  let score = (item["score"] as? NSNumber)?.intValue,
                  let value = ListenFeedback(rawValue: score)
            else { continue }
            result[msid] = value
        }
        return result
    }

    private func makeRequest(path: String, method: String, query: [URLQueryItem]) throws -> URLRequest {
        var request = try makeRequest(path: path, method: method)
        guard let url = request.url, var comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw ListenBrainzError.invalidURL
        }
        comps.queryItems = query
        guard let withQuery = comps.url else { throw ListenBrainzError.invalidURL }
        request.url = withQuery
        return request
    }

    private static func pathEscaped(_ component: String) -> String {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/")
        return component.addingPercentEncoding(withAllowedCharacters: allowed) ?? component
    }
}
