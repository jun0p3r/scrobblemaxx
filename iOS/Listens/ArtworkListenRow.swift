#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// Large row: artwork, title, album, artist, when, and length.
struct ArtworkListenRow: View {
    let entry: ListenEntry

    var body: some View {
        HStack(spacing: 12) {
            LibraryArtwork(track: entry.track, size: 56)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.body.weight(.semibold)).lineLimit(1)
                Text(entry.album).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                Text(entry.artist).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 6) {
                Text(entry.date, format: .relative(presentation: .named, unitsStyle: .abbreviated))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    StatusGlyph(entry: entry)
                    Text(Duration.seconds(entry.track.duration), format: .time(pattern: .minuteSecond))
                        .monospacedDigit()
                        .opacity(entry.track.duration > 0 ? 1 : 0)
                }
                .font(.caption)
                .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 2)
        .contentShape(.rect)
    }
}
#endif
