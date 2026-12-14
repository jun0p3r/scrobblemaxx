#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// Toolbar menu for row layout and the listen filter.
struct ListensOptionsMenu: View {
    @Binding var layout: ListensLayout
    @Binding var filter: ListensFilter

    var body: some View {
        Menu {
            Picker("Layout", selection: $layout) {
                Label("Artwork", systemImage: "rectangle.grid.1x2").tag(ListensLayout.artwork)
                Label("Compact", systemImage: "list.bullet").tag(ListensLayout.compact)
            }
            Picker("Show", selection: $filter) {
                ForEach(ListensFilter.allCases) { filter in
                    Label(filter.title, systemImage: filter.symbol).tag(filter)
                }
            }
            .pickerStyle(.menu)
        } label: {
            Label("View Options", systemImage: filter == .all
                  ? "line.3.horizontal.decrease"
                  : "line.3.horizontal.decrease.circle.fill")
        }
    }
}
#endif
