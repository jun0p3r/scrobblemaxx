import Foundation

/// A listen as stored on a ListenBrainz server.
public struct RemoteListen: Equatable, Sendable {
    public var listenedAt: Int
    public var track: Track
    /// MessyBrainz ID, used for love/hate feedback. Self-hosted servers may omit it.
    public var recordingMSID: String?

    public init(listenedAt: Int, track: Track, recordingMSID: String? = nil) {
        self.listenedAt = listenedAt
        self.track = track
        self.recordingMSID = recordingMSID
    }

    /// Parses one entry of the `payload.listens` array returned by `GET /1/user/{user}/listens`.
    public init?(json: [String: Any]) {
        guard let listenedAt = (json["listened_at"] as? NSNumber)?.intValue,
              let meta = json["track_metadata"] as? [String: Any],
              let artist = meta["artist_name"] as? String,
              let title = meta["track_name"] as? String
        else { return nil }

        let info = meta["additional_info"] as? [String: Any] ?? [:]
        var duration: TimeInterval = 0
        if let ms = (info["duration_ms"] as? NSNumber)?.doubleValue {
            duration = ms / 1000
        } else if let seconds = (info["duration"] as? NSNumber)?.doubleValue {
            duration = seconds
        }
        let album = meta["release_name"] as? String
        let msid = (json["recording_msid"] as? String) ?? (info["recording_msid"] as? String)

        self.init(
            listenedAt: listenedAt,
            track: Track(artist: artist, title: title, album: album?.isEmpty == true ? nil : album, duration: duration),
            recordingMSID: msid
        )
    }
}
