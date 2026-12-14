#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// Settings section for pausing scrobbling for a while, for example while someone else is
/// playing music on your account. Plays found during a pause are skipped, not saved for later.
struct PauseScrobblingSection: View {
    @ObservedObject var coordinator: ScrobbleCoordinator

    var body: some View {
        Section {
            if coordinator.isPaused, let until = coordinator.pausedUntil {
                LabeledContent("Paused Until", value: until.formatted(date: .abbreviated, time: .shortened))
                Button("Resume Scrobbling", action: coordinator.resumeScrobbling)
            } else {
                ForEach(ScrobblePause.allCases) { pause in
                    Button("Pause \(pause.title)") { coordinator.pauseScrobbling(pause) }
                }
            }
        } header: {
            Text("Pause Scrobbling")
        } footer: {
            Text("Plays found while paused are skipped and won't be scrobbled later.")
        }
    }
}
#endif
