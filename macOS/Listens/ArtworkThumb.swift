import ScrobblemaxxCore
import SwiftUI

/// Album art from the shared cache, fetched on demand, with the design's gray placeholder.
/// Decorative: the row's title and artist already describe the listen.
struct ArtworkThumb: View {
    @EnvironmentObject var engine: ScrobbleEngine
    let track: Track
    let size: Double
    let cornerRadius: Double
    @State private var image: NSImage?
    @State private var loadedKey: String?

    var body: some View {
        let key = ArtworkProvider.key(for: track)
        let displayed = (loadedKey == key ? image : nil) ?? ArtworkProvider.shared.memoryCached(for: track, size: .thumbnail)
        ZStack {
            Color.secondary.opacity(0.15)
            Image(systemName: "photo")
                .font(.system(size: size * 0.45))
                .foregroundStyle(.tertiary)
            if let displayed {
                Image(nsImage: displayed).resizable().aspectRatio(contentMode: .fill)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.primary.opacity(0.08))
        }
        .accessibilityHidden(true)
        .task(id: key) { await load(key: key) }
    }

    private func load(key: String) async {
        if let mem = ArtworkProvider.shared.memoryCached(for: track, size: .thumbnail) {
            image = mem
            loadedKey = key
            return
        }
        if let cached = await ArtworkProvider.shared.cached(for: track, size: .thumbnail) {
            guard !Task.isCancelled else { return }
            image = cached
            loadedKey = key
            return
        }
        // Brief delay so fast scrolling doesn't fire a lookup for every row it passes.
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        let fetched = await ArtworkProvider.shared.fetch(for: track, musicData: nil, client: engine.client, size: .thumbnail)
        guard !Task.isCancelled else { return }
        image = fetched
        loadedKey = key
    }
}
