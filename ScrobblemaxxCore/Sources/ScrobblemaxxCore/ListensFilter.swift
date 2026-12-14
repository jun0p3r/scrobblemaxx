import Foundation

public enum ListensFilter: String, CaseIterable, Identifiable, Sendable {
    case all, scrobbled, pending, failed, loved, hated

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "All Listens"
        case .scrobbled: return "Scrobbled"
        case .pending: return "Waiting to Send"
        case .failed: return "Rejected"
        case .loved: return "Loved"
        case .hated: return "Hated"
        }
    }

    public var symbol: String {
        switch self {
        case .all: return "music.note.list"
        case .scrobbled: return "checkmark.circle"
        case .pending: return "clock"
        case .failed: return "xmark.octagon"
        case .loved: return "heart"
        case .hated: return "heart.slash"
        }
    }
}
