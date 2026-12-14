import ScrobblemaxxCore
import SwiftUI

/// A small menu beside the Scrobbling switch for pausing for a while instead of turning
/// scrobbling off, or resuming early.
struct PauseScrobblingMenu: View {
    @ObservedObject var coordinator: ScrobbleCoordinator

    var body: some View {
        Menu {
            if coordinator.isPaused {
                Button("Resume Scrobbling", action: coordinator.resumeScrobbling)
            } else {
                ForEach(ScrobblePause.allCases) { pause in
                    Button("Pause \(pause.title)") { coordinator.pauseScrobbling(pause) }
                }
            }
        } label: {
            Label(coordinator.isPaused ? "Paused" : "Pause", systemImage: coordinator.isPaused ? "pause.circle.fill" : "pause.circle")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .font(.callout)
        .help(coordinator.isPaused ? "Resume scrobbling" : "Pause scrobbling for a while")
    }
}
