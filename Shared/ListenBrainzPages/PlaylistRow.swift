import ScrobblemaxxCore
import SwiftUI

struct PlaylistRow: View {
    let playlist: Playlist

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(playlist.title).fontWeight(.medium).lineLimit(1)
            HStack(spacing: 4) {
                Text("by \(playlist.creator)")
                if let created = playlist.created {
                    Text("·")
                    Text(created, format: .dateTime.month(.abbreviated).day().year())
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            if let annotation = playlist.plainAnnotation {
                Text(annotation).font(.callout).foregroundStyle(.tertiary).lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}
