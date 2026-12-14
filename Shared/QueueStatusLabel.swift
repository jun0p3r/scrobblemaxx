import SwiftUI

/// "3 scrobbles waiting to send · tried 2 min ago", "Sending 3 scrobbles…", or
/// "Offline · 3 scrobbles waiting" when there's no network. Shown in the Mac menu-bar panel
/// and on the iOS Scan and History tabs.
struct QueueStatusLabel: View {
    let count: Int
    let isOnline: Bool
    var isSending = false
    var lastAttempt: Date?

    var body: some View {
        if !isOnline {
            Label("Offline · ^[\(count) scrobble](inflect: true) waiting", systemImage: "wifi.slash")
        } else if isSending {
            Label("Sending ^[\(count) scrobble](inflect: true)…", systemImage: "arrow.up.circle")
        } else if let lastAttempt {
            Label {
                Text("^[\(count) scrobble](inflect: true) waiting · tried \(Text(lastAttempt, style: .relative)) ago")
            } icon: {
                Image(systemName: "clock.arrow.circlepath")
            }
        } else {
            Label("^[\(count) scrobble](inflect: true) waiting to send", systemImage: "clock.arrow.circlepath")
        }
    }
}
