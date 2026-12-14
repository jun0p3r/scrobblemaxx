import ScrobblemaxxCore
import SwiftUI

/// Listening activity plus top artists, tracks, and albums for a chosen range.
struct StatsPage: View {
    let session: ListenBrainzSession
    @AppStorage("stats.range") private var range: StatsRange = .thisMonth

    var body: some View {
        VStack(spacing: 0) {
            PageHeader {
                Picker("Range", selection: $range) {
                    ForEach(StatsRange.allCases) { range in
                        Text(range.title).tag(range)
                    }
                }
                .fixedSize()
                Spacer()
                Text("ListenBrainz updates stats about once a day.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ListeningActivityCard(session: session, range: range)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), alignment: .top)], spacing: 20) {
                        TopArtistsCard(session: session, range: range)
                        TopTracksCard(session: session, range: range)
                        TopAlbumsCard(session: session, range: range)
                    }
                }
                .padding(16)
            }
        }
    }
}
