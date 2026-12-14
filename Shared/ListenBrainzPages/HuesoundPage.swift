#if canImport(AppKit)
import AppKit
#endif
import ScrobblemaxxCore
import SwiftUI

/// Pick a color and browse releases whose cover art matches it.
struct HuesoundPage: View {
    let session: ListenBrainzSession
    @Environment(\.self) private var environment
    @State private var color = Color(red: 0.5, green: 0, blue: 0.25)

    var body: some View {
        VStack(spacing: 0) {
            PageHeader {
                ColorPicker("Cover color", selection: $color, supportsOpacity: false)
                    .fixedSize()
                Text("Releases whose cover art is closest to this color.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            AsyncContent(key: "huesound.\(hex)", emptyMessage: "No covers close to that color.") {
                // Wait for the color to settle so dragging in the picker doesn't fire a request per step.
                try await Task.sleep(for: .milliseconds(400))
                return try await session.client.releases(matchingColor: hex)
            } content: { releases in
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16, alignment: .top)], spacing: 20) {
                        ForEach(releases) { release in
                            ReleaseTile(art: release.coverArt, title: release.releaseName, subtitle: release.artistName)
                        }
                    }
                    .padding(16)
                }
            }
        }
    }

    /// The color as six hex digits, rounded so tiny picker movements reuse the same request.
    private var hex: String {
        let parts = srgbComponents.map { component in
            Int((component * 255).rounded()) / 4 * 4
        }
        return parts.map { String($0, radix: 16).leftPadded(to: 2) }.joined()
    }
}

private extension HuesoundPage {
    /// Red, green, and blue in sRGB. The Mac uses `NSColor` because `Color.resolve(in:)` needs
    /// macOS 14 and the Mac app supports 13; iOS (26.6+) resolves the color directly.
    var srgbComponents: [Double] {
        #if os(macOS)
        let rgb = NSColor(color).usingColorSpace(.sRGB) ?? .black
        return [rgb.redComponent, rgb.greenComponent, rgb.blueComponent].map(Double.init)
        #else
        let resolved = color.resolve(in: environment)
        return [resolved.red, resolved.green, resolved.blue].map { min(max(Double($0), 0), 1) }
        #endif
    }
}

private extension String {
    func leftPadded(to length: Int) -> String {
        count >= length ? self : String(repeating: "0", count: length - count) + self
    }
}
