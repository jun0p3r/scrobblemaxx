#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// iOS home for the ListenBrainz pages the Mac shows in its sidebar: Dashboard, Feed, and Explore.
struct BrowseView: View {
    @ObservedObject var coordinator: ScrobbleCoordinator
    let openSettings: () -> Void

    @State private var cache = PageDataCache()
    @State private var reloadToken = 0

    var body: some View {
        NavigationStack {
            List {
                BrowseSection(title: "My Dashboard", pages: BrowserPage.dashboardPages.filter { $0 != .listens })
                BrowseSection(title: "Feed", pages: BrowserPage.feedPages)
                BrowseSection(title: "Explore", pages: BrowserPage.explorePages)
            }
            .navigationTitle("Browse")
            .navigationSubtitle(coordinator.listenBrainzSession == nil ? "ListenBrainz not connected" : "ListenBrainz")
            .navigationDestination(for: BrowserPage.self) { page in
                BrowseDestination(
                    page: page,
                    session: coordinator.listenBrainzSession,
                    reloadToken: reloadToken,
                    openSettings: openSettings,
                    onReload: reload
                )
            }
        }
        .environment(\.pageDataCache, cache)
        .onChange(of: coordinator.listenBrainzAccountID) {
            // Pages cached for the previous account must not be shown for the new one.
            reload()
        }
    }

    /// Drops cached pages and rebuilds the page on screen so it fetches again.
    private func reload() {
        cache.removeAll()
        reloadToken += 1
    }
}
#endif
