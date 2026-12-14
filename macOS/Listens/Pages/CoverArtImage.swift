import ScrobblemaxxCore
import SwiftUI

/// Cover art from the Cover Art Archive, with a placeholder while loading or when missing.
/// Decorative: neighboring text names the release.
struct CoverArtImage: View {
    let art: CoverArtRef?
    let size: Double
    var pixelSize = 250

    var body: some View {
        AsyncImage(url: art?.url(size: pixelSize)) { image in
            image.resizable().aspectRatio(contentMode: .fill)
        } placeholder: {
            ZStack {
                Color.secondary.opacity(0.15)
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.35))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: max(3, size * 0.06)))
        .accessibilityHidden(true)
    }
}
