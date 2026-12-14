import Foundation

/// Listens from one calendar day, for showing a list with a header per day.
public struct ListenDay: Identifiable, Equatable, Sendable {
    /// The start of the day.
    public let date: Date
    public let entries: [ListenEntry]

    public var id: Date { date }

    /// Splits listens into days, keeping their order. Neighboring listens from the same day go
    /// together, so the list should already be sorted by time.
    public static func group(_ entries: [ListenEntry], calendar: Calendar = .current) -> [ListenDay] {
        var days: [ListenDay] = []
        var current: [ListenEntry] = []
        var currentDay: Date?
        for entry in entries {
            let day = calendar.startOfDay(for: entry.date)
            if day != currentDay, let currentDay {
                days.append(ListenDay(date: currentDay, entries: current))
                current = []
            }
            currentDay = day
            current.append(entry)
        }
        if let currentDay {
            days.append(ListenDay(date: currentDay, entries: current))
        }
        return days
    }
}
