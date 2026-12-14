import ScrobblemaxxCore
import SwiftUI

/// The small cover beside a recent scrobble in the menu-bar panel. Shows an already decoded
/// thumbnail at once, otherwise reads it from the disk cache without blocking the panel.
struct RecentRowThumb: View {
    let track: Track
    @State private var image: NSImage?
    @State private var loadedKey: String?

    var body: some View {
        let key = ArtworkProvider.key(for: track)
        let displayed = (loadedKey == key ? image : nil) ?? ArtworkProvider.shared.memoryCached(for: track, size: .thumbnail)
        ZStack {
            Color.primary.opacity(0.08)
            Image(systemName: "music.note").font(.caption).foregroundStyle(.secondary)
            if let displayed {
                Image(nsImage: displayed).resizable().aspectRatio(contentMode: .fill)
            }
        }
        .frame(width: 26, height: 26)
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .accessibilityHidden(true)
        .task(id: key) { await load(key: key) }
    }

    private func load(key: String) async {
        if let memory = ArtworkProvider.shared.memoryCached(for: track, size: .thumbnail) {
            image = memory
            loadedKey = key
            return
        }
        let disk = await ArtworkProvider.shared.cached(for: track, size: .thumbnail)
        guard !Task.isCancelled else { return }
        image = disk
        loadedKey = key
    }
}
