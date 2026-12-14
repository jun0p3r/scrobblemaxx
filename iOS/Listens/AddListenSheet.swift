#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// Sheet for adding a listen by hand.
struct AddListenSheet: View {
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
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $title)
                    TextField("Artist", text: $artist)
                    TextField("Album (optional)", text: $album)
                }
                Section {
                    DatePicker("Listened", selection: $date, in: ...Date.now)
                }
            }
            .navigationTitle("Add Listen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: cancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: add)
                        .disabled(!canAdd)
                }
            }
        }
        .presentationDetents([.medium])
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
#endif
