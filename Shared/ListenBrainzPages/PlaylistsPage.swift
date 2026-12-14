import ScrobblemaxxCore
import SwiftUI

/// Your playlists, or the ones ListenBrainz made for you. Selecting one shows its tracks.
/// Must be inside a `NavigationStack` (`PageRouter` provides one on the Mac).
struct PlaylistsPage: View {
    let session: ListenBrainzSession
    let createdFor: Bool

    var body: some View {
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
            .pageListStyle()
        }
        .navigationDestination(for: Playlist.self) { playlist in
            PlaylistDetailView(session: session, summary: playlist)
        }
    }
}
