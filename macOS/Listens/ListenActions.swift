import AppKit
import ScrobblemaxxCore
import SwiftUI

/// Row actions shared by the "More" menu and the context menus.
struct ListenActions: View {
    let entry: ListenEntry
    @ObservedObject var model: ListensBrowserModel
    let onEdit: (ListenEntry) -> Void
    @EnvironmentObject private var engine: ScrobbleEngine

    var body: some View {
        if entry.recordingMSID != nil {
            Button(entry.feedback == .love ? "Remove Love" : "Love", action: toggleLove)
            Button(entry.feedback == .hate ? "Remove Hate" : "Hate", action: toggleHate)
            Divider()
        }
        if entry.historyID != nil {
            Button("Edit Scrobble…", action: edit)
        }
        Button("Play in Music", action: play)
            .help("Plays the song from your Music library, or searches Apple Music if Music isn't open or doesn't have it")
        Button("Copy Title and Artist", action: copy)
        Button("Search in Apple Music", action: searchAppleMusic)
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

    /// Plays from the library when possible; otherwise opens an Apple Music search.
    private func play() {
        Task {
            if await !engine.playInMusic(entry.track) {
                searchAppleMusic()
            }
        }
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
