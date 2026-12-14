import Charts
import ScrobblemaxxCore
import SwiftUI

/// Bar chart of listens per day, week, or month across the range.
struct ListeningActivityCard: View {
    let session: ListenBrainzSession
    let range: StatsRange

    var body: some View {
        StatsCard(title: "Listening Activity") {
            AsyncContent(key: "stats.activity.\(range.rawValue)", emptyMessage: "No activity calculated for \(range.title.lowercased()) yet.") {
                try await session.client.listeningActivity(username: session.username, range: range)
            } content: { activity in
                Chart(activity) { period in
                    BarMark(
                        x: .value("Period", period.localStart, unit: unit),
                        y: .value("Listens", period.listenCount)
                    )
                    .foregroundStyle(Color.accentColor)
                }
                .frame(height: 180)
            }
            .frame(minHeight: 180)
        }
    }

    /// ListenBrainz reports days for week and month ranges, months for years, and years for all time.
    private var unit: Calendar.Component {
        switch range {
        case .thisWeek, .week, .thisMonth, .month, .quarter: .day
        case .thisYear, .year: .month
        case .allTime: .year
        }
    }
}
