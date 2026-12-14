import Foundation

/// One item in a user's ListenBrainz feed: a listen, love, follow, recommendation, pin, or notice.
public struct FeedEvent: Decodable, Hashable, Identifiable, Sendable {
    public var id: Int?
    public var created: Int
    public var eventType: String
    public var userName: String
    public var metadata: FeedEventMetadata

    public var date: Date { Date(timeIntervalSince1970: TimeInterval(created)) }
    public var stableID: String { id.map(String.init) ?? "\(eventType)|\(userName)|\(created)" }
}
