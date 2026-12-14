import AppKit
import ScrobblemaxxCore
import SwiftUI

/// Your recent listens that ListenBrainz couldn't match to a MusicBrainz recording.
/// Matching them happens on the website, which can search MusicBrainz.
struct LinkListensPage: View {
    let session: ListenBrainzSession

    private static let linkURL = URL(string: "https://listenbrainz.org/settings/link-listens/")

    var body: some View {
        VStack(spacing: 0) {
            PageHeader {
                Text("Listens from your last 1,000 that aren't matched to MusicBrainz, so they're left out of stats and recommendations.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Link on ListenBrainz…", action: openLinkPage)
                    .disabled(Self.linkURL == nil || !session.client.isOfficialServer)
            }
            AsyncContent(key: "unlinked.\(session.username)", emptyMessage: "Every recent listen is matched. Nice.") {
                try await session.client.listens(username: session.username, count: 1000)
                    .filter { !$0.isLinked }
            } content: { listens in
                List(listens, id: \.listenedAt) { listen in
                    UnlinkedListenRow(listen: listen)
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }
        }
    }

    private func openLinkPage() {
        guard let url = Self.linkURL else { return }
        NSWorkspace.shared.open(url)
    }
}
