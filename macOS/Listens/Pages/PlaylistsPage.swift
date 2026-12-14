import ScrobblemaxxCore
import SwiftUI

/// Your playlists, or the ones ListenBrainz made for you. Selecting one shows its tracks.
struct PlaylistsPage: View {
    let session: ListenBrainzSession
    let createdFor: Bool

    var body: some View {
        NavigationStack {
            AsyncContent(
                key: createdFor ? "playlists.createdFor" : "playlists.own",
                emptyMessage: createdFor
                    ? "ListenBrainz makes weekly playlists once it knows your taste."
                    : "Playlists you make on ListenBrainz will show up here."
            ) {
                try await session.client.playlists(username: session.username, createdFor: createdFor)
            } content: { playlists in
                List(playlists) { playlist in
                    NavigationLink(value: playlist) {
                        PlaylistRow(playlist: playlist)
                    }
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }
            .navigationDestination(for: Playlist.self) { playlist in
                PlaylistDetailView(session: session, summary: playlist)
            }
        }
    }
}
