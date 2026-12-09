import SwiftUI

/// Full-track progress bar with an interactive marker showing the scrobble threshold.
struct TrackProgressBar: View {
    let position: TimeInterval
    let duration: TimeInterval
    let marker: Double?          // 0...1, nil when the track can't be scrobbled
    let scrobbled: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var hoveringMarker = false
    @State private var tooltipWidth: CGFloat = 110

    private var fraction: Double { duration > 0 ? min(max(position / duration, 0), 1) : 0 }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let width = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.primary.opacity(0.22))
                        .frame(height: 5)
                    Capsule()
                        .fill(.primary)
                        .frame(width: max(0, width * fraction), height: 5)
                    if let marker {
                        let markerX = width * marker
                        Capsule()
                            .fill(scrobbled ? Color.green : Color.primary)
                            .frame(width: hoveringMarker ? 3.5 : 2.5, height: hoveringMarker ? 15 : 12)
                            .shadow(color: .black.opacity(0.35), radius: 1.5)
                            .offset(x: markerX - (hoveringMarker ? 1.75 : 1.25))
                            .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8), value: scrobbled)

                        // Generous hit target around the scrobble threshold marker.
                        Color.clear
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                            .offset(x: markerX - 12)
                            .onHover { hovering in
                                if reduceMotion {
                                    hoveringMarker = hovering
                                } else {
                                    withAnimation(.easeOut(duration: 0.14)) { hoveringMarker = hovering }
                                }
                            }
                            .accessibilityElement()
                            .accessibilityLabel(scrobbled ? "Scrobbled" : "Scrobbles at \(Self.format(marker * duration))")

                        if hoveringMarker {
                            let clampedX = min(max(markerX - tooltipWidth / 2, 0), max(0, width - tooltipWidth))
                            tooltip(marker: marker)
                                .background(
                                    GeometryReader { proxy in
                                        Color.clear.preference(key: TooltipWidthKey.self, value: proxy.size.width)
                                    }
                                )
                                .onPreferenceChange(TooltipWidthKey.self) { measured in
                                    if measured > 0 { tooltipWidth = measured }
                                }
                                .fixedSize()
                                .frame(width: width, alignment: .leading)
                                .offset(x: clampedX, y: -24)
                                .transition(.opacity)
                                .allowsHitTesting(false)
                        }
                    }
                }
                .frame(height: 15)
            }
            .frame(height: 15)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Playback progress")
            .accessibilityValue("\(Self.format(position)) of \(Self.format(duration))")

            HStack {
                Text(Self.format(position))
                Spacer()
                if marker == nil {
                    Text("Too short to scrobble")
                }
                Spacer()
                Text(Self.format(duration))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func tooltip(marker: Double) -> some View {
        let content = Group {
            if scrobbled {
                Label("Scrobbled", systemImage: "checkmark.circle.fill")
            } else {
                Text("Scrobbles at \(Self.format(marker * duration))")
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(scrobbled ? Color.green : Color.primary)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)

        if #available(macOS 26, *) {
            content
                .glassEffect(.regular, in: .capsule)
        } else if reduceTransparency {
            content
                .background(Color(nsColor: .windowBackgroundColor), in: Capsule())
                .overlay(Capsule().strokeBorder(.primary.opacity(0.15)))
                .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
        } else {
            content
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.primary.opacity(0.12)))
                .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
        }
    }

    static func format(_ t: TimeInterval) -> String {
        guard t.isFinite, t >= 0 else { return "–:––" }
        let s = Int(t.rounded(.down))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

private struct TooltipWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
