import ScrobblemaxxCore
import SwiftUI

/// The "list" layout: a sortable table matching the Sketch list view.
struct ListensTable: View {
    @ObservedObject var model: ListensBrowserModel
    let onEdit: (ListenEntry) -> Void

    @State private var selection = Set<ListenEntry.ID>()

    var body: some View {
        Table(model.visibleEntries, selection: $selection, sortOrder: $model.sortOrder) {
            TableColumn("✓") { entry in
                ScrobbledMark(entry: entry, sourceName: model.sourceName)
            }
            .width(18)

            TableColumn("Name", value: \.title) { entry in
                HStack(spacing: 6) {
                    ArtworkThumb(track: entry.track, size: 16, cornerRadius: 3)
                    Text(entry.title).fontWeight(.medium).lineLimit(1)
                }
                .task { await loadMoreIfLast(entry) }
            }
            .width(min: 140, ideal: 180)

            TableColumn("Album", value: \.album) { entry in
                Text(entry.album).foregroundStyle(.secondary).lineLimit(1)
            }
            .width(min: 100, ideal: 150)

            TableColumn("Artist", value: \.artist) { entry in
                Text(entry.artist).foregroundStyle(.secondary).lineLimit(1)
            }
            .width(min: 100, ideal: 150)

            TableColumn("Date Added", value: \.timestamp) { entry in
                Text(entry.date, format: .dateTime.year(.twoDigits).month(.defaultDigits).day().hour().minute())
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .width(min: 120, ideal: 140)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: true))
        .contextMenu(forSelectionType: ListenEntry.ID.self) { ids in
            if ids.count == 1, let entry = entry(in: ids) {
                ListenActions(entry: entry, model: model, onEdit: onEdit)
            }
        } primaryAction: { ids in
            if let entry = entry(in: ids) { onEdit(entry) }
        }
    }

    private func entry(in ids: Set<ListenEntry.ID>) -> ListenEntry? {
        model.visibleEntries.first { ids.contains($0.id) }
    }

    /// Fetches the next page from the server when the last row scrolls into view.
    private func loadMoreIfLast(_ entry: ListenEntry) async {
        guard entry.id == model.visibleEntries.last?.id else { return }
        await model.loadMore()
    }
}
