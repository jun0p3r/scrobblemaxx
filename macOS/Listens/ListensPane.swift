import ScrobblemaxxCore
import SwiftUI

/// The Listens detail pane: the table or artwork rows, or an empty state.
struct ListensPane: View {
    @ObservedObject var model: ListensBrowserModel
    let viewMode: ListensViewMode
    let onEdit: (ListenEntry) -> Void

    var body: some View {
        if model.visibleEntries.isEmpty {
            EmptyListensView(
                isLoading: model.isLoading,
                isFiltered: model.isFiltered,
                errorMessage: model.errorMessage
            )
        } else {
            switch viewMode {
            case .list: ListensTable(model: model, onEdit: onEdit)
            case .fat: ListensFatList(model: model, onEdit: onEdit)
            }
        }
    }
}
