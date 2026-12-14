import ScrobblemaxxCore
import SwiftUI

/// A square grid of covers from your top albums for a range.
struct CoverArtCollagePage: View {
    let session: ListenBrainzSession
    @AppStorage("collage.range") private var range: StatsRange = .thisMonth
    @AppStorage("collage.size") private var size = 4

    var body: some View {
        VStack(spacing: 0) {
            PageHeader {
                Picker("Range", selection: $range) {
                    ForEach(StatsRange.allCases) { range in
                        Text(range.title).tag(range)
                    }
                }
                .fixedSize()
                Picker("Grid", selection: $size) {
                    Text("3 × 3").tag(3)
                    Text("4 × 4").tag(4)
                    Text("5 × 5").tag(5)
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            AsyncContent(key: "collage.\(range.rawValue).\(size)", emptyMessage: "No album stats with cover art for this range yet.") {
                // Ask for extra so albums without art can be skipped and the grid still fills.
                try await session.client.topReleaseGroups(username: session.username, range: range, count: size * size * 2)
                    .filter { $0.coverArt != nil }
                    .prefix(size * size)
                    .map { $0 }
            } content: { albums in
                GeometryReader { proxy in
                    let side = max(0, min(proxy.size.width, proxy.size.height) - 32)
                    let cell = side / Double(size)
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: 0), count: size), spacing: 0) {
                        ForEach(albums) { album in
                            CoverArtImage(art: album.coverArt, size: cell, pixelSize: cell > 250 ? 500 : 250, cornerRadius: 0)
                                .help(Text(verbatim: "\(album.releaseGroupName) — \(album.artistName)"))
                        }
                    }
                    .frame(width: side, height: side, alignment: .topLeading)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        CollageShareButton(albums: albums, columns: size, rangeTitle: range.title)
                    }
                }
            }
        }
    }
}
