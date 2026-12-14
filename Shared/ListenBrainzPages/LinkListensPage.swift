import ScrobblemaxxCore
import SwiftUI

/// Your recent listens that ListenBrainz couldn't match to a MusicBrainz recording.
/// Matching them happens on the website, which can search MusicBrainz.
struct LinkListensPage: View {
    @Environment(\.openURL) private var openURL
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
                // Imports can produce identical listens, so rows are identified by position too.
                // The list never changes after loading, which makes that safe.
                List(Array(listens.enumerated()), id: \.offset) { _, listen in
                    UnlinkedListenRow(listen: listen)
                }
                .pageListStyle()
            }
        }
    }

    private func openLinkPage() {
        guard let url = Self.linkURL else { return }
        openURL(url)
    }
}
