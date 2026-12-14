import ScrobblemaxxCore
import SwiftUI

/// The "fat" layout: artwork rows matching the Sketch fat view.
struct ListensFatList: View {
    @ObservedObject var model: ListensBrowserModel
    let onEdit: (ListenEntry) -> Void

    @State private var selection: ListenEntry.ID?

    var body: some View {
        List(selection: $selection) {
            if model.isSortedByTime {
                ForEach(ListenDay.group(model.visibleEntries)) { day in
                    Section {
                        rows(day.entries)
                    } header: {
                        ListenDayHeader(day: day)
                    }
                }
            } else {
                rows(model.visibleEntries)
            }
            if model.isLoading {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
            }
        }
        .listStyle(.inset)
    }

    private func rows(_ entries: [ListenEntry]) -> some View {
        ForEach(entries) { entry in
            FatListenRow(entry: entry, model: model, selected: selection == entry.id, onEdit: onEdit)
                .tag(entry.id)
                .contextMenu { ListenActions(entry: entry, model: model, onEdit: onEdit) }
                .task { await loadMoreIfLast(entry) }
        }
    }

    /// Fetches the next page from the server when the last row scrolls into view.
    private func loadMoreIfLast(_ entry: ListenEntry) async {
        guard entry.id == model.visibleEntries.last?.id else { return }
        await model.loadMore()
    }
}
