import AppKit
import ScrobblemaxxCore
import SwiftUI

/// Artists similar to one artist, strongest connection first. Each opens its ListenBrainz page.
struct SimilarArtistsList: View {
    let artistMBID: String
    let artistName: String

    var body: some View {
        AsyncContent(key: "similarArtists.\(artistMBID)", emptyMessage: "No similar artists known for \(artistName).") {
            Array(try await ListenBrainzClient.similarArtists(to: artistMBID).prefix(40))
        } content: { artists in
            let strongest = Double(artists.map(\.score).max() ?? 1)
            List(artists) { artist in
                Button { open(artist) } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(artist.name).lineLimit(1)
                            if let comment = artist.comment, !comment.isEmpty {
                                Text(comment).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        Spacer(minLength: 8)
                        ProgressView(value: Double(artist.score), total: strongest)
                            .frame(width: 120)
                            .accessibilityLabel("Similarity")
                        Image(systemName: "arrow.up.right.square")
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.vertical, 2)
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
    }

    private func open(_ artist: SimilarArtist) {
        guard let url = URL(string: "https://listenbrainz.org/artist/\(artist.artistMbid)/") else { return }
        NSWorkspace.shared.open(url)
    }
}
