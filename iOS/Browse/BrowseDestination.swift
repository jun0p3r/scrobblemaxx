#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// One ListenBrainz page pushed from Browse, with Reload in the toolbar and pull to refresh.
struct BrowseDestination: View {
    let page: BrowserPage
    let session: ListenBrainzSession?
    let reloadToken: Int
    let openSettings: () -> Void
    let onReload: () -> Void

    var body: some View {
        PageRouter(page: page, session: session, openSettings: openSettings)
            .id(reloadToken)
            .navigationTitle(page.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Reload", systemImage: "arrow.clockwise", action: onReload)
                        .disabled(session == nil)
                }
            }
            .refreshable { onReload() }
    }
}
#endif
