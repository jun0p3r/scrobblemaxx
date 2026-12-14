#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// Artwork from the user's Apple Music library, matched by title and artist.
/// Decorative: the row's text already describes the listen.
struct LibraryArtwork: View {
    let track: Track
    let size: Double
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.secondary.opacity(0.15)
            Image(systemName: "music.note")
                .font(.system(size: size * 0.4))
                .foregroundStyle(.tertiary)
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.12))
        .accessibilityHidden(true)
        .task(id: "\(track.artist)|\(track.title)") {
            image = await LibraryArtworkCache.shared.image(for: track, side: size * 2)
        }
    }
}
#endif
