import Foundation

/// Listen count for one period (a day, week, or month) of a stats range.
public struct ListeningActivity: Decodable, Hashable, Identifiable, Sendable {
    public var fromTs: Int
    public var toTs: Int
    public var timeRange: String
    public var listenCount: Int

    public var id: Int { fromTs }

    public init(fromTs: Int, toTs: Int, timeRange: String, listenCount: Int) {
        self.fromTs = fromTs
        self.toTs = toTs
        self.timeRange = timeRange
        self.listenCount = listenCount
    }
    public var start: Date { Date(timeIntervalSince1970: TimeInterval(fromTs)) }

    /// ListenBrainz returns the previous period too (for "this year vs last year" charts).
    /// Keeps only the period containing the latest item: its week, month, quarter, or year.
    public static func currentPeriod(of items: [ListeningActivity], range: StatsRange) -> [ListeningActivity] {
        guard range != .allTime, let latest = items.max(by: { $0.fromTs < $1.fromTs }) else { return items }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        calendar.firstWeekday = 2 // ListenBrainz weeks start on Monday.

        let components: [Calendar.Component] = switch range {
        case .thisWeek, .week: [.yearForWeekOfYear, .weekOfYear]
        case .thisMonth, .month: [.year, .month]
        case .quarter, .thisYear, .year, .allTime: [.year]
        }
        let key = { (item: ListeningActivity) -> [Int] in
            var values = components.map { calendar.component($0, from: item.start) }
            if range == .quarter {
                values.append(((calendar.component(.month, from: item.start)) - 1) / 3)
            }
            return values
        }
        let current = key(latest)
        return items.filter { key($0) == current }.sorted { $0.fromTs < $1.fromTs }
    }
}
