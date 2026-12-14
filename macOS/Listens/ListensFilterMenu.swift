import ScrobblemaxxCore
import SwiftUI

/// Toolbar menu for the listen filter, reloading, and sending queued listens.
struct ListensFilterMenu: View {
    @ObservedObject var model: ListensBrowserModel
    let canSendWaiting: Bool

    var body: some View {
        Menu {
            Picker("Show", selection: $model.filter) {
                ForEach(ListensFilter.allCases) { filter in
                    Label(filter.title, systemImage: filter.symbol).tag(filter)
                }
            }
            .pickerStyle(.inline)
            Divider()
            Button("Reload from \(model.sourceName)", action: reload)
            Button("Send Waiting Listens", action: sendWaiting)
                .disabled(!canSendWaiting)
        } label: {
            Label("Filter", systemImage: model.filter == .all
                  ? "line.3.horizontal.decrease"
                  : "line.3.horizontal.decrease.circle.fill")
        }
        .help("Filter listens")
    }

    private func reload() {
        Task { await model.reload() }
    }

    private func sendWaiting() {
        Task { await model.coordinator.flushQueue() }
    }
}
