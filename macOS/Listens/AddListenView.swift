import ScrobblemaxxCore
import SwiftUI

/// Sheet for adding a listen by hand.
struct AddListenView: View {
    let onAdd: (Track, Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var artist = ""
    @State private var album = ""
    @State private var date = Date.now

    private var canAdd: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && !artist.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add Listen").font(.headline)
            Form {
                TextField("Title", text: $title)
                TextField("Artist", text: $artist)
                TextField("Album", text: $album, prompt: Text("Optional"))
                DatePicker("Listened", selection: $date, in: ...Date.now)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button("Add Listen", action: add)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canAdd)
            }
        }
        .padding(20)
        .frame(width: 360)
    }

    private func cancel() {
        dismiss()
    }

    private func add() {
        let trimmedAlbum = album.trimmingCharacters(in: .whitespaces)
        onAdd(Track(
            artist: artist.trimmingCharacters(in: .whitespaces),
            title: title.trimmingCharacters(in: .whitespaces),
            album: trimmedAlbum.isEmpty ? nil : trimmedAlbum,
            duration: 0
        ), date)
        dismiss()
    }
}
