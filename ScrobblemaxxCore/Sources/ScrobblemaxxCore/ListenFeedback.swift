import Foundation

/// ListenBrainz recording feedback: love = 1, hate = -1, cleared = 0.
public enum ListenFeedback: Int, Codable, Sendable {
    case hate = -1
    case none = 0
    case love = 1
}
