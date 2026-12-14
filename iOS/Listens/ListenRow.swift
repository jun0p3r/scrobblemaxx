#if os(iOS)
import ScrobblemaxxCore
import SwiftUI
import UIKit

/// One listen. Tapping it shows its actions (love, hate, edit, copy, search in Apple Music);
/// the same actions are available by swiping and from the context menu.
struct ListenRow: View {
    let entry: ListenEntry
    let layout: ListensLayout
    @ObservedObject var model: ListensBrowserModel
    let onEdit: (ListenEntry) -> Void
    @Environment(\.openURL) private var openURL
    @State private var showingActions = false

    private var canGiveFeedback: Bool { entry.recordingMSID != nil }

    var body: some View {
        Button(action: showActions) {
            VStack {
                switch layout {
                case .artwork: ArtworkListenRow(entry: entry)
                case .compact: CompactListenRow(entry: entry)
                }
            }
        }
        .buttonStyle(.plain)
        .confirmationDialog(entry.title, isPresented: $showingActions, titleVisibility: .visible) {
            if canGiveFeedback {
                Button(entry.feedback == .love ? "Remove Love" : "Love", action: toggleLove)
                Button(entry.feedback == .hate ? "Remove Hate" : "Hate", action: toggleHate)
            }
            if entry.historyID != nil {
                Button("Edit Scrobble", action: edit)
            }
            Button("Copy Title and Artist", action: copy)
            Button("Search in Apple Music", action: searchAppleMusic)
        } message: {
            Text(entry.artist)
        }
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
            Button("Copy Title and Artist", systemImage: "doc.on.doc", action: copy)
            Button("Search in Apple Music", systemImage: "magnifyingglass", action: searchAppleMusic)
        }
    }

    private func showActions() {
        showingActions = true
    }

    private func searchAppleMusic() {
        if let url = AppleMusicSearch.url(for: "\(entry.title) \(entry.artist)") {
            openURL(url)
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

    private func copy() {
        UIPasteboard.general.string = "\(entry.title) — \(entry.artist)"
    }
}
#endif
