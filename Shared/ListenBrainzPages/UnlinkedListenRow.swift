import ScrobblemaxxCore
import SwiftUI

struct UnlinkedListenRow: View {
    let listen: RemoteListen

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "link.badge.plus")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(listen.track.title).lineLimit(1)
                Text(listen.track.album.map { "\(listen.track.artist) · \($0)" } ?? listen.track.artist)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(Date(timeIntervalSince1970: TimeInterval(listen.listenedAt)),
                 format: .dateTime.year(.twoDigits).month(.defaultDigits).day().hour().minute())
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
