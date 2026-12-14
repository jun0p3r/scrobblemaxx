import ScrobblemaxxCore
import SwiftUI

/// Recordings you've loved or hated, with a way to take the feedback back.
struct TastePage: View {
    let session: ListenBrainzSession
    @Environment(\.pageDataCache) private var cache
    @State private var score: ListenFeedback = .love
    @State private var refresh = 0
    @State private var actionError: String?

    var body: some View {
        VStack(spacing: 0) {
            PageHeader {
                Picker("Show", selection: $score) {
                    Label("Loved", systemImage: "heart").tag(ListenFeedback.love)
                    Label("Hated", systemImage: "heart.slash").tag(ListenFeedback.hate)
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            AsyncContent(
                key: "taste.\(score.rawValue).\(refresh)",
                emptyMessage: score == .love
                    ? "Love tracks from the Listens page and they'll show up here."
                    : "Tracks you hate will show up here."
            ) {
                try await session.client.recordingFeedback(username: session.username, score: score)
            } content: { items in
                List(items) { item in
                    TasteRow(item: item, onRemove: remove)
                }
                .pageListStyle()
            }
        }
        .errorAlert("Couldn't Update Feedback", message: $actionError)
    }

    private func remove(_ item: RecordingFeedback) {
        Task {
            do {
                if let mbid = item.recordingMbid {
                    try await session.client.submitFeedback(.none, recordingMBID: mbid)
                } else if let msid = item.recordingMsid {
                    try await session.client.submitFeedback(.none, recordingMSID: msid)
                }
                // Drop every cached Taste list, not just the visible one: `refresh` starts over
                // at 0 when the page is rebuilt, which would otherwise bring back the old list.
                cache?.removeAll(prefix: "taste.")
                refresh += 1
            } catch {
                actionError = error.localizedDescription
            }
        }
    }
}
