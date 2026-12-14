import AppKit
import SwiftUI

/// Stand-in for sidebar pages that aren't built yet.
struct PlaceholderPane: View {
    let page: BrowserPage
    let profileURL: URL?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: page.symbol)
                .font(.largeTitle)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text(page.title).font(.headline)
            Text("This page isn't built yet.").foregroundStyle(.secondary)
            if profileURL != nil {
                Button("Open ListenBrainz Profile", action: openProfile)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func openProfile() {
        guard let profileURL else { return }
        NSWorkspace.shared.open(profileURL)
    }
}
