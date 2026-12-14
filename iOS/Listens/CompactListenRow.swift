#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// Small row: thumbnail, title, "artist · album", and date.
struct CompactListenRow: View {
    let entry: ListenEntry

    var body: some View {
        HStack(spacing: 10) {
            LibraryArtwork(track: entry.track, size: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title).font(.subheadline.weight(.medium)).lineLimit(1)
                Text(entry.album.isEmpty ? entry.artist : "\(entry.artist) · \(entry.album)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            StatusGlyph(entry: entry).font(.caption)
            Text(entry.date, format: .dateTime.month(.defaultDigits).day().hour().minute())
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .contentShape(.rect)
    }
}
#endif
