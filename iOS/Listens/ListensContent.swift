#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// The list of listens, or the right empty state.
struct ListensContent: View {
    @ObservedObject var model: ListensBrowserModel
    let layout: ListensLayout
    let onEdit: (ListenEntry) -> Void

    var body: some View {
        if model.visibleEntries.isEmpty {
            if model.isLoading {
                ProgressView()
            } else if !model.searchText.isEmpty {
                ContentUnavailableView.search
            } else if model.filter != .all {
                ContentUnavailableView(
                    "No Matching Listens",
                    systemImage: model.filter.symbol,
                    description: Text("Nothing matches the “\(model.filter.title)” filter.")
                )
            } else {
                ContentUnavailableView(
                    "No Listens Yet",
                    systemImage: "music.note.list",
                    description: Text(model.errorMessage ?? "Songs you scrobble will show up here.")
                )
            }
        } else {
            List {
                ForEach(ListenDay.group(model.visibleEntries)) { day in
                    Section {
                        ForEach(day.entries) { entry in
                            ListenRow(entry: entry, layout: layout, model: model, onEdit: onEdit)
                                .task { await loadMoreIfLast(entry) }
                        }
                    } header: {
                        ListenDayHeader(day: day)
                    }
                }
                if model.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
        }
    }

    /// Fetches the next page from the server when the last row scrolls into view.
    private func loadMoreIfLast(_ entry: ListenEntry) async {
        guard entry.id == model.visibleEntries.last?.id else { return }
        await model.loadMore()
    }
}
#endif
