import AppKit
import ScrobblemaxxCore
import SwiftUI

/// Row actions shared by the "More" menu and the context menus.
struct ListenActions: View {
    let entry: ListenEntry
    @ObservedObject var model: ListensBrowserModel
    let onEdit: (ListenEntry) -> Void

    var body: some View {
        if entry.recordingMSID != nil {
            Button(entry.feedback == .love ? "Remove Love" : "Love", action: toggleLove)
            Button(entry.feedback == .hate ? "Remove Hate" : "Hate", action: toggleHate)
            Divider()
        }
        if entry.historyID != nil {
            Button("Edit Scrobble…", action: edit)
        }
        Button("Copy Title and Artist", action: copy)
        Button("Search in Apple Music", action: searchAppleMusic)
        if entry.isPending {
            Divider()
            Button("Cancel Scrobble", action: cancelPending)
        } else if entry.source == .remote, entry.recordingMSID != nil {
            Divider()
            Button("Delete Listen…", action: confirmDelete)
        }
    }

    private func cancelPending() {
        model.cancelPending(entry)
    }

    /// Asks first, since a deleted listen can't be restored.
    private func confirmDelete() {
        let alert = NSAlert()
        alert.messageText = "Delete “\(entry.title)” from ListenBrainz?"
        alert.informativeText = "This removes the listen from your ListenBrainz history and stats. It can't be undone."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        alert.buttons.first?.hasDestructiveAction = true
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Task { await model.deleteListen(entry) }
    }

    private func toggleLove() {
        Task { await model.toggleFeedback(.love, for: entry) }
    }

    private func toggleHate() {
        Task { await model.toggleFeedback(.hate, for: entry) }
    }

    private func edit() {
        onEdit(entry)
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("\(entry.title) — \(entry.artist)", forType: .string)
    }

    private func searchAppleMusic() {
        var components = URLComponents()
        components.scheme = "music"
        components.host = "music.apple.com"
        components.path = "/search"
        components.queryItems = [URLQueryItem(name: "term", value: "\(entry.title) \(entry.artist)")]
        if let url = components.url {
            NSWorkspace.shared.open(url)
        }
    }
}
