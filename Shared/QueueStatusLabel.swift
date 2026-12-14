import SwiftUI

/// "3 scrobbles waiting to send", or "Offline · 3 scrobbles waiting" when there's no network.
/// Shown in the Mac menu-bar panel and on the iOS Scan and History tabs.
struct QueueStatusLabel: View {
    let count: Int
    let isOnline: Bool

    var body: some View {
        if isOnline {
            Label("^[\(count) scrobble](inflect: true) waiting to send", systemImage: "clock.arrow.circlepath")
        } else {
            Label("Offline · ^[\(count) scrobble](inflect: true) waiting", systemImage: "wifi.slash")
        }
    }
}
