#if os(iOS)
import SwiftUI

/// A titled group of ListenBrainz pages in the Browse list.
struct BrowseSection: View {
    let title: String
    let pages: [BrowserPage]

    var body: some View {
        Section(title) {
            ForEach(pages, id: \.self) { page in
                NavigationLink(value: page) {
                    Label(page.title, systemImage: page.symbol)
                }
            }
        }
    }
}
#endif
