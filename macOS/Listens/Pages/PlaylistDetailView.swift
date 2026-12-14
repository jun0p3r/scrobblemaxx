import AppKit
import ScrobblemaxxCore
import SwiftUI

/// A playlist's tracks, loaded on demand.
struct PlaylistDetailView: View {
    let session: ListenBrainzSession
    let summary: Playlist

    var body: some View {
        AsyncContent(key: "playlist.\(summary.mbid)", emptyMessage: "This playlist has no tracks.") {
            try await session.client.playlist(mbid: summary.mbid)?.track
        } content: { tracks in
            List {
                if let annotation = summary.plainAnnotation {
                    Text(annotation)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                }
                ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                    PlaylistTrackRow(number: index + 1, track: track)
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
        .navigationTitle(summary.title)
        .toolbar {
            ToolbarItem {
                Button(action: openOnWeb) {
                    Label("Open on ListenBrainz", systemImage: "safari")
                }
                .help("Open on ListenBrainz")
            }
        }
    }

    private func openOnWeb() {
        guard let url = URL(string: summary.identifier) else { return }
        NSWorkspace.shared.open(url)
    }
}
