import ScrobblemaxxCore
import SwiftUI

/// One artwork row. Love, hate, and "More" appear on hover or selection.
struct FatListenRow: View {
    let entry: ListenEntry
    @ObservedObject var model: ListensBrowserModel
    let selected: Bool
    let onEdit: (ListenEntry) -> Void
    @State private var hovering = false

    private var showActions: Bool { hovering || selected }

    var body: some View {
        HStack(spacing: 12) {
            ArtworkThumb(track: entry.track, size: 44, cornerRadius: 4)

            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title).font(.body.weight(.semibold)).lineLimit(1)
                Text(entry.album.isEmpty ? " " : entry.album).foregroundStyle(.secondary).lineLimit(1)
                Text(entry.artist).foregroundStyle(.secondary).lineLimit(1)
            }
            .font(.callout)

            Spacer(minLength: 12)

            // Both layers stay in the hierarchy; hovering only changes their opacity.
            ZStack(alignment: .trailing) {
                Image(systemName: entry.feedback == .hate ? "heart.slash.fill" : "heart.fill")
                    .foregroundStyle(.secondary)
                    .opacity(!showActions && entry.feedback != .none ? 1 : 0)
                    .accessibilityHidden(true)

                HStack(spacing: 18) {
                    FeedbackButton(value: .love, entry: entry, model: model)
                    FeedbackButton(value: .hate, entry: entry, model: model)
                    Menu {
                        ListenActions(entry: entry, model: model, onEdit: onEdit)
                    } label: {
                        Label("More", systemImage: "ellipsis")
                            .labelStyle(.iconOnly)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("More")
                }
                .foregroundStyle(selected ? Color.white : Color.accentColor)
                .opacity(showActions ? 1 : 0)
                .allowsHitTesting(showActions)
            }
            .padding(.trailing, 24)

            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: entry.isPending ? "clock" : "exclamationmark.triangle.fill")
                        .opacity(entry.isPending || entry.isFailed ? 1 : 0)
                        .help(entry.isPending ? "Waiting to send" : "Not accepted by the service")
                        .accessibilityLabel(entry.isPending ? "Waiting to send" : "Not accepted by the service")
                        .accessibilityHidden(!entry.isPending && !entry.isFailed)
                    Text(ListenDateFormat.relative.string(from: entry.date))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                Text(entry.track.duration > 0 ? ListenDateFormat.duration(entry.track.duration) : "")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 4)
        .frame(minHeight: 56)
        .contentShape(.rect)
        .background {
            RoundedRectangle(cornerRadius: 6)
                .fill(.primary.opacity(hovering && !selected ? 0.06 : 0))
                .padding(.horizontal, -6)
        }
        .onHover { hovering = $0 }
    }
}
