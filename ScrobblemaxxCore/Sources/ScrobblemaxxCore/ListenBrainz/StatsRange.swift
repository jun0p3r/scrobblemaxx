/// Time ranges ListenBrainz calculates statistics for.
public enum StatsRange: String, CaseIterable, Identifiable, Sendable {
    case thisWeek = "this_week"
    case thisMonth = "this_month"
    case thisYear = "this_year"
    case week, month, quarter, year
    case allTime = "all_time"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .thisWeek: "This Week"
        case .thisMonth: "This Month"
        case .thisYear: "This Year"
        case .week: "Last Week"
        case .month: "Last Month"
        case .quarter: "Last Quarter"
        case .year: "Last Year"
        case .allTime: "All Time"
        }
    }
}
