#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// iPhone/iPad take on the macOS Listens browser: artwork rows (or compact rows), search,
/// filters, love/hate, and adding a listen by hand.
struct ListensView: View {
    @StateObject private var model: ListensBrowserModel

    @AppStorage("listensViewMode") private var layout: ListensLayout = .artwork
    @State private var addingListen = false
    @State private var editingItem: HistoryItem?

    init(coordinator: ScrobbleCoordinator) {
        _model = StateObject(wrappedValue: ListensBrowserModel(coordinator: coordinator))
    }

    init(model: ListensBrowserModel) {
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        NavigationStack {
            ListensContent(model: model, layout: layout, onEdit: edit)
                .navigationTitle("Listens")
                .navigationSubtitle(Text("^[\(model.totalCount) Song](inflect: true) · \(model.sourceName)"))
                .searchable(text: $model.searchText, prompt: "Title, artist, or album")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        ListensOptionsMenu(layout: $layout, filter: $model.filter)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        ExportListensButton(entries: model.visibleEntries)
                            .labelStyle(.iconOnly)
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add Listen", systemImage: "plus", action: showAddListen)
                            .disabled(model.coordinator.activeServices.isEmpty)
                    }
                }
                .refreshable { await model.reload() }
                .sheet(isPresented: $addingListen) {
                    AddListenSheet(onAdd: model.addListen)
                }
                .sheet(item: $editingItem) { item in
                    EditScrobbleSheet(mode: .historyItem(item))
                }
                .errorAlert("Couldn't Update \(model.sourceName)", message: $model.alertMessage)
        }
        .task { await model.reload() }
    }

    private func showAddListen() {
        addingListen = true
    }

    private func edit(_ entry: ListenEntry) {
        guard let id = entry.historyID,
              let item = model.coordinator.history.first(where: { $0.id == id })
        else { return }
        editingItem = item
    }
}
#endif
