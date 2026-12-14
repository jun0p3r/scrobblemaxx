import ScrobblemaxxCore
import SwiftUI

/// New albums and singles across ListenBrainz from the last few days or weeks.
struct FreshReleasesPage: View {
    let session: ListenBrainzSession
    @AppStorage("freshReleases.days") private var days = 7

    var body: some View {
        VStack(spacing: 0) {
            PageHeader {
                Picker("Released in the last", selection: $days) {
                    Text("Week").tag(7)
                    Text("2 Weeks").tag(14)
                    Text("Month").tag(30)
                    Text("3 Months").tag(90)
                }
                .fixedSize()
            }
            AsyncContent(key: "freshReleases.\(days)", emptyMessage: "No releases in that window.") {
                try await session.client.freshReleases(days: days)
            } content: { releases in
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16, alignment: .top)], spacing: 20) {
                        ForEach(releases) { release in
                            ReleaseTile(
                                art: release.coverArt,
                                title: release.releaseName,
                                subtitle: release.artistCreditName,
                                detail: [release.releaseGroupPrimaryType, release.releaseDate]
                                    .compactMap { $0 }
                                    .joined(separator: " · ")
                            )
                        }
                    }
                    .padding(16)
                }
            }
        }
    }
}
