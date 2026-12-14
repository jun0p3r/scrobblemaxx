import ScrobblemaxxCore
import SwiftUI

/// Artists related to one of your top artists, from ListenBrainz Labs.
struct MusicNeighborhoodPage: View {
    let session: ListenBrainzSession
    @State private var selectedArtist: TopArtist?

    var body: some View {
        AsyncContent(key: "neighborhood.topArtists.\(session.username)", emptyMessage: "ListenBrainz needs some stats about you first.") {
            try await session.client.topArtists(username: session.username, range: .allTime, count: 25)
                .filter { $0.artistMbid != nil }
        } content: { artists in
            VStack(spacing: 0) {
                PageHeader {
                    Picker("Artists like", selection: $selectedArtist) {
                        ForEach(artists) { artist in
                            Text(artist.artistName).tag(Optional(artist))
                        }
                    }
                    .fixedSize()
                }
                if let artist = selectedArtist ?? artists.first, let mbid = artist.artistMbid {
                    SimilarArtistsList(artistMBID: mbid, artistName: artist.artistName)
                }
            }
            .onAppear { selectedArtist = selectedArtist ?? artists.first }
        }
    }
}
