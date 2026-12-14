import ScrobblemaxxCore
import SwiftUI

/// Settings switch for removing "Remastered", "Explicit", and deluxe-edition tags before scrobbling.
struct CleanUpTitlesToggle: View {
    @ObservedObject var coordinator: ScrobbleCoordinator
    let title: LocalizedStringKey

    var body: some View {
        Toggle(title, isOn: $coordinator.cleanUpTitles)
    }
}
