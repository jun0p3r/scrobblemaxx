import SwiftUI

/// Sidebar of ListenBrainz destinations, grouped like the ListenBrainz website.
struct BrowserSidebar: View {
    @Binding var selection: BrowserPage?
    let sourceName: String
    let listenCount: Int

    @AppStorage("sidebar.dashboardExpanded") private var dashboardExpanded = true
    @AppStorage("sidebar.feedExpanded") private var feedExpanded = false
    @AppStorage("sidebar.exploreExpanded") private var exploreExpanded = false

    var body: some View {
        List(selection: $selection) {
            Section(sourceName) {
                DisclosureGroup(isExpanded: $dashboardExpanded) {
                    ForEach(BrowserPage.dashboardPages, id: \.self) { page in
                        Label(page.title, systemImage: page.symbol)
                            .badge(page == .listens ? listenCount : 0)
                            .tag(Optional(page))
                    }
                } label: {
                    Label("My Dashboard", systemImage: "square.grid.2x2")
                }

                DisclosureGroup(isExpanded: $feedExpanded) {
                    ForEach(BrowserPage.feedPages, id: \.self) { page in
                        Label(page.title, systemImage: page.symbol).tag(Optional(page))
                    }
                } label: {
                    SidebarCountedLabel(title: "Feed", symbol: "dot.radiowaves.left.and.right",
                                        count: BrowserPage.feedPages.count)
                }

                DisclosureGroup(isExpanded: $exploreExpanded) {
                    ForEach(BrowserPage.explorePages, id: \.self) { page in
                        Label(page.title, systemImage: page.symbol).tag(Optional(page))
                    }
                } label: {
                    SidebarCountedLabel(title: "Explore", symbol: "safari",
                                        count: BrowserPage.explorePages.count)
                }
            }
        }
        .listStyle(.sidebar)
    }
}
