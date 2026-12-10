#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

struct EditScrobbleSheet: View {
    enum Mode {
        case pendingPlay(DetectedPlay)
        case historyItem(HistoryItem)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @EnvironmentObject var scanner: IOSLibraryScanner

    let mode: Mode

    @State private var title: String
    @State private var artist: String
    @State private var album: String
    @State private var albumArtist: String
    @State private var remember = false
    @State private var saving = false

    init(mode: Mode) {
        self.mode = mode
        let track: Track
        switch mode {
        case .pendingPlay(let play): track = play.scrobble.track
        case .historyItem(let item): track = item.scrobble.track
        }
        _title = State(initialValue: track.title)
        _artist = State(initialValue: track.artist)
        _album = State(initialValue: track.album ?? "")
        _albumArtist = State(initialValue: track.albumArtist ?? "")
    }

    private var alreadySent: Bool {
        if case .historyItem(let item) = mode {
            return [.sent, .resent].contains(item.status)
        }
        return false
    }

    private var canSave: Bool {
        !artist.trimmingCharacters(in: .whitespaces).isEmpty
            && !title.trimmingCharacters(in: .whitespaces).isEmpty
            && !saving
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Track Details") {
                    TextField("Title", text: $title)
                    TextField("Artist", text: $artist)
                    TextField("Album", text: $album)
                    TextField("Album Artist", text: $albumArtist)
                }

                Section {
                    Toggle("Always apply this correction", isOn: $remember)
                } footer: {
                    Text("Future scans of this song will automatically use these corrected tags.")
                }

                if alreadySent {
                    Section {
                        Label(
                            "This play was already scrobbled. A corrected scrobble will be sent with the original timestamp and your listening history will open so you can remove the old entry.",
                            systemImage: "info.circle"
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(alreadySent ? "Edit Scrobble" : "Edit Track")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(alreadySent ? "Resend" : "Save") {
                        save()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        saving = true
        switch mode {
        case .pendingPlay(let play):
            scanner.updatePendingPlay(
                id: play.id,
                artist: artist,
                title: title,
                album: album,
                albumArtist: albumArtist,
                remember: remember
            )
            dismiss()

        case .historyItem(let item):
            Task {
                let urls = await scanner.coordinator.editHistoryItem(
                    id: item.id,
                    artist: artist,
                    title: title,
                    album: album,
                    albumArtist: albumArtist,
                    remember: remember
                )
                saving = false
                for url in urls { openURL(url) }
                dismiss()
            }
        }
    }
}
#endif
