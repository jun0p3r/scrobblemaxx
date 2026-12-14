import AppKit
import SwiftUI

@MainActor
enum ListensWindow {
    static let id = "listens"
    /// Captured from a SwiftUI view so code outside SwiftUI can open the window.
    static var opener: OpenWindowAction?

    /// Opens the Listens browser and brings it in front of other apps.
    static func open(_ openWindow: OpenWindowAction? = nil) {
        if let openWindow { opener = openWindow }
        if let existing = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix(id) == true }),
           existing.isVisible || existing.isMiniaturized {
            if existing.isMiniaturized {
                existing.deminiaturize(nil)
            }
            existing.makeKeyAndOrderFront(nil)
        } else {
            opener?(id: id)
        }
        activate()
    }

    static func setDockIconVisible(_ visible: Bool) {
        NSApp.setActivationPolicy(visible ? .regular : .accessory)
        if visible { activate() }
    }

    private static func activate() {
        if #available(macOS 14, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
