import AppKit

/// Opens the Listens browser when Scrobblemaxx is launched again (Finder, Spotlight,
/// Launchpad, or the Dock icon) while it is already running.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainActor.assumeIsolated { ListensWindow.open() }
        return false
    }
}
