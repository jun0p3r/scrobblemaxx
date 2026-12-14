import ScrobblemaxxCore
import SwiftUI

/// A numbered row for top-N lists. Clicking or tapping it searches Apple Music for the item;
/// its context menu adds a link to the item's ListenBrainz or MusicBrainz page when known.
struct RankedRow: View {
    @Environment(\.openURL) private var openURL
    let rank: Int
    let title: String
    var subtitle: String?
    var art: CoverArtRef?
    var showsArt = true
    let count: Int
    var link: ExternalLink?

    /// What to search for: the title, plus the artist when there is one.
    private var searchTerm: String {
        [title, subtitle].compactMap { $0 }.joined(separator: " ")
    }

    var body: some View {
        Button(action: searchAppleMusic) {
            RankedRowLabel(rank: rank, title: title, subtitle: subtitle, art: art, showsArt: showsArt, count: count)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Search in Apple Music")
        .contextMenu {
            Button("Search in Apple Music", systemImage: "magnifyingglass", action: searchAppleMusic)
            if let link {
                Button(link.title, systemImage: "safari", action: openLink)
            }
        }
    }

    private func searchAppleMusic() {
        if let url = AppleMusicSearch.url(for: searchTerm) {
            openURL(url)
        }
    }

    private func openLink() {
        if let link {
            openURL(link.url)
        }
    }
}
