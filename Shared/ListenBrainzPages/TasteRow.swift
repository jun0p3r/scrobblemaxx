import ScrobblemaxxCore
import SwiftUI

/// A loved or hated recording with its cover, date, and a remove button.
struct TasteRow: View {
    let item: RecordingFeedback
    let onRemove: (RecordingFeedback) -> Void

    private var isLove: Bool { item.score > 0 }

    var body: some View {
        HStack(spacing: 10) {
            CoverArtImage(art: item.trackMetadata?.mbidMapping?.coverArt, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.trackMetadata?.trackName ?? "Unknown Track").lineLimit(1)
                Text(item.trackMetadata?.artistName ?? "").font(.callout).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(item.date, format: .dateTime.month(.abbreviated).day().year())
                .font(.callout)
                .foregroundStyle(.secondary)
            Button(action: remove) {
                Label(isLove ? "Remove Love" : "Remove Hate", systemImage: isLove ? "heart.fill" : "heart.slash.fill")
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
            .help(isLove ? "Remove Love" : "Remove Hate")
        }
        .padding(.vertical, 2)
    }

    private func remove() {
        onRemove(item)
    }
}
