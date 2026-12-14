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
        try await submitFeedback(["recording_msid": recordingMSID, "score": feedback.rawValue])
    }

    /// Loves, hates, or clears feedback for a MusicBrainz recording (used by Taste, where
    /// matched listens have an MBID but may have no MSID).
    public func submitFeedback(_ feedback: ListenFeedback, recordingMBID: String) async throws {
        try await submitFeedback(["recording_mbid": recordingMBID, "score": feedback.rawValue])
    }

    /// Deletes one listen from the user's ListenBrainz history, identified by its time and
    /// MessyBrainz ID. ListenBrainz removes it from stats in its next cleanup run.
    public func deleteListen(listenedAt: Int, recordingMSID: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: [
            "listened_at": listenedAt,
            "recording_msid": recordingMSID,
        ])
        let request = try makeRequest(path: "/1/delete-listen", method: "POST", body: body)
        _ = try await perform(request)
    }

    private func submitFeedback(_ payload: [String: Any]) async throws {
        let body = try JSONSerialization.data(withJSONObject: payload)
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
}
