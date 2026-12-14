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

    /// The period's calendar day at local midnight. ListenBrainz periods start at midnight UTC,
    /// which falls on the previous day in time zones west of UTC; charts should use this instead.
    public var localStart: Date {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC") ?? .current
        let day = utc.dateComponents([.year, .month, .day], from: start)
        return Calendar.current.date(from: day) ?? start
    }

    /// ListenBrainz returns the previous period too (for "this year vs last year" charts).
    /// Keeps only the period containing the latest item: its week, month, quarter, or year.
    public static func currentPeriod(of items: [ListeningActivity], range: StatsRange) -> [ListeningActivity] {
        guard range != .allTime, let latest = items.max(by: { $0.fromTs < $1.fromTs }) else { return items }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        calendar.firstWeekday = 2 // ListenBrainz weeks start on Monday.

        if range == .quarter {
            let latestMonth = calendar.dateComponents([.year, .month], from: latest.start)
            if let monthStart = calendar.date(from: latestMonth),
               let quarterStart = calendar.date(byAdding: .month, value: -2, to: monthStart) {
                return items.filter { $0.start >= quarterStart }.sorted { $0.fromTs < $1.fromTs }
            }
        }

        let components: [Calendar.Component] = switch range {
        case .thisWeek, .week: [.yearForWeekOfYear, .weekOfYear]
        case .thisMonth, .month: [.year, .month]
        case .quarter, .thisYear, .year, .allTime: [.year]
        }
        let key = { (item: ListeningActivity) -> [Int] in
            components.map { calendar.component($0, from: item.start) }
        }
        let current = key(latest)
        return items.filter { key($0) == current }.sorted { $0.fromTs < $1.fromTs }
    }
}
