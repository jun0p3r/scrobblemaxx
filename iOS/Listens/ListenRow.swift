#if os(iOS)
import ScrobblemaxxCore
import SwiftUI
import UIKit

/// One tappable listen with swipe and context-menu actions for love, hate, edit, and copy.
struct ListenRow: View {
    let entry: ListenEntry
    let layout: ListensLayout
    @ObservedObject var model: ListensBrowserModel
    let onEdit: (ListenEntry) -> Void

    private var canGiveFeedback: Bool { entry.recordingMSID != nil }

    var body: some View {
        Button(action: edit) {
            VStack {
                switch layout {
                case .artwork: ArtworkListenRow(entry: entry)
                case .compact: CompactListenRow(entry: entry)
                }
            }
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            if canGiveFeedback {
                Button(entry.feedback == .love ? "Unlove" : "Love",
                       systemImage: entry.feedback == .love ? "heart.slash" : "heart.fill",
                       action: toggleLove)
                    .tint(.pink)
            }
        }
        .swipeActions(edge: .trailing) {
            if canGiveFeedback {
                Button(entry.feedback == .hate ? "Clear" : "Hate", systemImage: "heart.slash.fill", action: toggleHate)
                    .tint(.gray)
            }
        }
        .contextMenu {
            if canGiveFeedback {
                Button(entry.feedback == .love ? "Remove Love" : "Love", systemImage: "heart", action: toggleLove)
                Button(entry.feedback == .hate ? "Remove Hate" : "Hate", systemImage: "heart.slash", action: toggleHate)
            }
            if entry.historyID != nil {
                Button("Edit Scrobble", systemImage: "pencil", action: edit)
            }
            Button("Play in Music", systemImage: "play", action: play)
            Button("Copy Title and Artist", systemImage: "doc.on.doc", action: copy)
        }
    }

    private func edit() {
        onEdit(entry)
    }

    private func toggleLove() {
        Task { await model.toggleFeedback(.love, for: entry) }
    }

    private func toggleHate() {
        Task { await model.toggleFeedback(.hate, for: entry) }
    }

    private func play() {
        LibraryPlayer.play(entry.track)
    }

    private func copy() {
        UIPasteboard.general.string = "\(entry.title) — \(entry.artist)"
    }
}
#endif
