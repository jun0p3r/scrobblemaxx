import ScrobblemaxxCore
import SwiftUI

/// Prepares the collage as an image in the background, then offers it through the system
/// share button (Save Image, AirDrop, Messages, and so on).
struct CollageShareButton: View {
    let albums: [TopReleaseGroup]
    let columns: Int
    let rangeTitle: String
    @State private var fileURL: URL?
    @State private var failed = false

    /// Changes whenever the grid would look different, so the image is rebuilt.
    private var renderKey: String {
        "\(columns)|" + albums.map(\.id).joined(separator: ",")
    }

    var body: some View {
        Group {
            if let fileURL {
                ShareLink(item: fileURL) {
                    Label("Share Collage", systemImage: "square.and.arrow.up")
                }
            } else if failed {
                Label("Couldn't Prepare Image", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Preparing collage image")
            }
        }
        .help("Share this collage as an image")
        .task(id: renderKey) { await render() }
    }

    private func render() async {
        fileURL = nil
        failed = false
        do {
            fileURL = try await CollageRenderer.render(
                albums.map { $0.coverArt?.url(size: CollageRenderer.cellPixels) },
                columns: columns,
                title: "Cover Art Collage – \(rangeTitle)"
            )
        } catch is CancellationError {
            return
        } catch {
            failed = true
        }
    }
}
