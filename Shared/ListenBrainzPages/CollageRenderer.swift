import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Draws a square grid of cover art into a PNG file, for sharing the Cover Art Collage.
/// Works the same on macOS and iOS because it uses CoreGraphics rather than view rendering
/// (`ImageRenderer` can't capture covers that `AsyncImage` is still loading).
enum CollageRenderer {
    /// Pixel size of each cover in the exported image.
    static let cellPixels = 500

    /// Downloads each cover, draws them row by row (`columns` wide), and writes the result to a
    /// temporary PNG. Covers that fail to download are left as gray squares.
    static func render(_ urls: [URL?], columns: Int, title: String) async throws -> URL {
        let covers = await downloadCovers(urls)
        let side = columns * cellPixels
        guard let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { throw CocoaError(.fileWriteUnknown) }

        context.setFillColor(gray: 0.85, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        for (index, cover) in covers.enumerated() {
            guard let cover else { continue }
            let column = index % columns
            let row = index / columns
            // CoreGraphics puts the origin at the bottom left, so rows count down from the top.
            let rect = CGRect(x: column * cellPixels, y: side - (row + 1) * cellPixels,
                              width: cellPixels, height: cellPixels)
            context.draw(cover, in: rect)
        }
        guard let image = context.makeImage() else { throw CocoaError(.fileWriteUnknown) }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(title).png")
        try? FileManager.default.removeItem(at: url)
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
        return url
    }

    /// Fetches all covers at once, keeping their order. Responses usually come from the URL
    /// cache, since the collage on screen has just loaded the same images.
    private static func downloadCovers(_ urls: [URL?]) async -> [CGImage?] {
        await withTaskGroup(of: (Int, CGImage?).self) { group in
            for (index, url) in urls.enumerated() {
                group.addTask {
                    guard let url, let (data, _) = try? await URLSession.shared.data(from: url),
                          let source = CGImageSourceCreateWithData(data as CFData, nil)
                    else { return (index, nil) }
                    return (index, CGImageSourceCreateImageAtIndex(source, 0, nil))
                }
            }
            var covers = [CGImage?](repeating: nil, count: urls.count)
            for await (index, image) in group {
                covers[index] = image
            }
            return covers
        }
    }
}
