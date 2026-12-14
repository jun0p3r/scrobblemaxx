import ScrobblemaxxCore
import SwiftUI

struct TopAlbumsCard: View {
    let session: ListenBrainzSession
    let range: StatsRange

    var body: some View {
        StatsCard(title: "Top Albums") {
            AsyncContent(key: "stats.albums.\(range.rawValue)", emptyMessage: "No album stats yet.") {
                try await session.client.topReleaseGroups(username: session.username, range: range, count: 10)
            } content: { albums in
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(albums.enumerated()), id: \.element.id) { index, album in
                        RankedRow(rank: index + 1, title: album.releaseGroupName, subtitle: album.artistName,
                                  art: album.coverArt, count: album.listenCount, link: .album(album.releaseGroupMbid))
                    }
                }
            }
        }
    }
}
