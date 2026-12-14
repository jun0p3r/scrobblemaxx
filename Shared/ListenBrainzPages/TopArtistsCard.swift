import ScrobblemaxxCore
import SwiftUI

struct TopArtistsCard: View {
    let session: ListenBrainzSession
    let range: StatsRange

    var body: some View {
        StatsCard(title: "Top Artists") {
            AsyncContent(key: "stats.artists.\(range.rawValue)", emptyMessage: "No artist stats yet.") {
                try await session.client.topArtists(username: session.username, range: range, count: 10)
            } content: { artists in
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(artists.enumerated()), id: \.element.id) { index, artist in
                        RankedRow(rank: index + 1, title: artist.artistName, showsArt: false, count: artist.listenCount,
                                      link: .artist(artist.artistMbid))
                    }
                }
            }
        }
    }
}
