import SwiftUI

/// Shown on ListenBrainz pages when no ListenBrainz account is connected.
struct ConnectListenBrainzPrompt: View {
    @EnvironmentObject var engine: ScrobbleEngine
    let page: BrowserPage

    var body: some View {
        VStack(spacing: 10) {
            PageMessage(
                symbol: page.symbol,
                title: page.title,
                message: "Connect a ListenBrainz account in Settings to see \(page.title)."
            )
            .frame(maxHeight: 220)
            Button("Open Account Settings…", action: openSettings)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func openSettings() {
        AuxWindow.showSettings(engine, tab: .account)
    }
}
