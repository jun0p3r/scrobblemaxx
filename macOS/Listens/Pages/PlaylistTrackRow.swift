import ScrobblemaxxCore
import SwiftUI

struct PlaylistTrackRow: View {
    let number: Int
    let track: PlaylistTrack

    var body: some View {
        HStack(spacing: 10) {
            Text(number, format: .number)
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 22, alignment: .trailing)
            VStack(alignment: .leading, spacing: 1) {
                Text(track.title).lineLimit(1)
                Text(track.album.map { "\(track.creator) · \($0)" } ?? track.creator)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if let duration = track.duration {
                Text(Duration.milliseconds(duration), format: .time(pattern: .minuteSecond))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
