import SwiftUI

/// The menu-bar icon. It is on screen from launch, so it also hands SwiftUI's `openWindow`
/// to `ListensWindow` for AppKit callers such as the app delegate.
struct MenuBarLabel: View {
    let scrobbling: Bool
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(nsImage: MenuBarIcon.image(scrobbling: scrobbling))
            .onAppear { ListensWindow.opener = openWindow }
    }
}
