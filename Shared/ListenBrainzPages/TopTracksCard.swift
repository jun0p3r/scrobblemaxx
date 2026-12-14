import ScrobblemaxxCore
import SwiftUI

struct TopTracksCard: View {
    let session: ListenBrainzSession
    let range: StatsRange

    var body: some View {
        StatsCard(title: "Top Tracks") {
            AsyncContent(key: "stats.tracks.\(range.rawValue)", emptyMessage: "No track stats yet.") {
                try await session.client.topRecordings(username: session.username, range: range, count: 10)
            } content: { tracks in
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                        RankedRow(rank: index + 1, title: track.trackName, subtitle: track.artistName,
                                  art: track.coverArt, count: track.listenCount, link: .recording(track.recordingMbid))
                    }
                }
            }
        }
    }
}
