import ScrobblemaxxCore
import SwiftUI

/// The list view's checkmark column: shows whether a listen reached a service. Read-only.
struct ScrobbledMark: View {
    let entry: ListenEntry
    let sourceName: String

    var body: some View {
        Image(systemName: entry.isScrobbled ? "checkmark.square.fill" : "square")
            .foregroundStyle(entry.isScrobbled ? Color.accentColor : .secondary)
            .help(status)
            .accessibilityLabel(status)
    }

    private var status: String {
        switch entry.source {
        case .remote: "On \(sourceName)"
        case .local(.sent): "Scrobbled"
        case .local(.resent): "Correction sent"
        case .local(.queued): "Waiting to send"
        case .local(.ignored): "Ignored by service"
        case .local(.rejected): "Rejected by service"
        }
    }
}
