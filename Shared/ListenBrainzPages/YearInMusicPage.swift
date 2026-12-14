import ScrobblemaxxCore
import SwiftUI

/// Your ListenBrainz Year in Music: totals, top artists, tracks, albums, and genres.
struct YearInMusicPage: View {
    let session: ListenBrainzSession
    /// ListenBrainz numbers reports by Gregorian year, whatever calendar the device uses.
    private static let gregorian = Calendar(identifier: .gregorian)
    @State private var year = gregorian.component(.year, from: .now) - 1

    private var years: [Int] {
        let current = Self.gregorian.component(.year, from: .now)
        return Array((2021...current).reversed())
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader {
                Picker("Year", selection: $year) {
                    ForEach(years, id: \.self) { year in
                        Text(String(year)).tag(year)
                    }
                }
                .fixedSize()
                Spacer()
                Text("Reports are published at the end of each year.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            AsyncContent(key: "yearInMusic.\(year)", emptyMessage: "No Year in Music report for \(String(year)).", isEmpty: { _ in false }) {
                try await session.client.yearInMusic(username: session.username, year: year)
            } content: { report in
                ScrollView {
                    YearInMusicReport(report: report)
                        .padding(16)
                }
            }
        }
    }
}
