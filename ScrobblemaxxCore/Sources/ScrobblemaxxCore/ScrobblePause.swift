import Foundation

/// The lengths offered when pausing scrobbling (for example while someone else plays music).
public enum ScrobblePause: String, CaseIterable, Identifiable, Sendable {
    case oneHour
    case untilTomorrow

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .oneHour: "For 1 Hour"
        case .untilTomorrow: "Until Tomorrow"
        }
    }

    /// When a pause started at `now` ends. "Until tomorrow" ends at the next midnight.
    public func endDate(from now: Date = .now, calendar: Calendar = .current) -> Date {
        switch self {
        case .oneHour:
            return now.addingTimeInterval(60 * 60)
        case .untilTomorrow:
            let startOfToday = calendar.startOfDay(for: now)
            return calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now.addingTimeInterval(24 * 60 * 60)
        }
    }
}
