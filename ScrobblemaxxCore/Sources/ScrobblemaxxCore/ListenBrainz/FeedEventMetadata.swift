/// The parts of a feed event's `metadata` the app shows. Each event type fills a different subset.
public struct FeedEventMetadata: Decodable, Hashable, Sendable {
    public var trackMetadata: TrackSummary?
    /// Follow events: who followed whom.
    public var userName0: String?
    public var userName1: String?
    /// Notifications (may contain HTML) and pin blurbs.
    public var message: String?
    public var blurbContent: String?
}
