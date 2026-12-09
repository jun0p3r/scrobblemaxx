import ScrobblemaxxCore
import SwiftUI

struct EditScrobbleView: View {
    @EnvironmentObject var engine: ScrobbleEngine
    let target: EditTarget
    let alreadySent: Bool

    @State private var artist: String
    @State private var title: String
    @State private var album: String
    @State private var albumArtist: String
    @State private var remember = false

    init(target: EditTarget, track: Track, alreadySent: Bool) {
        self.target = target
        self.alreadySent = alreadySent
        _artist = State(initialValue: track.artist)
        _title = State(initialValue: track.title)
        _album = State(initialValue: track.album ?? "")
        _albumArtist = State(initialValue: track.albumArtist ?? "")
    }

    private var canSave: Bool {
        !artist.trimmingCharacters(in: .whitespaces).isEmpty
            && !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Track Details") {
                    TextField("Title", text: $title, prompt: Text("Required"))
                    TextField("Artist", text: $artist, prompt: Text("Required"))
                    TextField("Album", text: $album, prompt: Text("Optional"))
                    TextField("Album Artist", text: $albumArtist, prompt: Text("Optional"))
                }

                Section {
                    Toggle("Always apply this correction to this track", isOn: $remember)
                } footer: {
                    Text("Future plays of this track in Music will automatically use these tags.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if alreadySent {
                    Section {
                        Label("This track was already scrobbled. A corrected scrobble will be sent with the original timestamp and your listening history will open so you can delete the old entry.",
                              systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button("Cancel") { AuxWindow.close("edit") }
                    .keyboardShortcut(.cancelAction)
                Button(alreadySent ? "Send Correction" : "Save") {
                    engine.applyEdit(target, artist: artist, title: title, album: album,
                                     albumArtist: albumArtist, remember: remember)
                    AuxWindow.close("edit")
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .frame(width: 440)
        .fixedSize()
    }
}
