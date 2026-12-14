#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// A list row with the waiting-scrobble count (and whether the phone is offline), plus a
/// button to try sending right away. Shown on the Scan and History tabs while the queue isn't empty.
struct QueueStatusRow: View {
    @ObservedObject var coordinator: ScrobbleCoordinator

    var body: some View {
        HStack {
            QueueStatusLabel(count: coordinator.queue.count,
                             isOnline: coordinator.isOnline,
                             isSending: coordinator.isSending,
                             lastAttempt: coordinator.lastSendAttempt)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Send Now", action: sendNow)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!coordinator.isOnline || coordinator.isSending)
        }
    }

    private func sendNow() {
        Task { await coordinator.flushQueue() }
    }
}
#endif
