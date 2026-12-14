/// The `track_metadata` object ListenBrainz uses in feedback and feed events.
public struct TrackSummary: Decodable, Hashable, Sendable {
    public var artistName: String
    public var trackName: String
    public var releaseName: String?
    public var mbidMapping: MBIDMapping?
}
