import AppKit
import ScrobblemaxxCore
import SwiftUI

@main
struct ScrobblemaxxApp: App {
    @StateObject private var engine: ScrobbleEngine

    init() {
        let engine = ScrobbleEngine()
        _engine = StateObject(wrappedValue: engine)

        // When launched directly from Xcode or `swift run` (without an .app bundle / Info.plist),
        // macOS defaults the process to `.prohibited`, which blocks presenting auxiliary NSWindows.
        DispatchQueue.main.async {
            if NSApp.activationPolicy() == .prohibited {
                NSApp.setActivationPolicy(.accessory)
            }
            if !engine.hasCompletedOnboarding {
                AuxWindow.showOnboarding(engine)
            }
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environmentObject(engine)
        } label: {
            Image(nsImage: MenuBarIcon.image(scrobbling: engine.playerState == .playing && engine.enabled))
        }
        .menuBarExtraStyle(.window)

        Window("Listens", id: ListensWindow.id) {
            ListensBrowserView(coordinator: engine.coordinator)
                .environmentObject(engine)
        }
        .defaultSize(width: 900, height: 560)
    }
}

enum ListensWindow {
    static let id = "listens"

    /// Opens the Listens browser from the menu-bar panel and brings it in front of other apps.
    @MainActor
    static func open(_ openWindow: OpenWindowAction) {
        if NSApp.activationPolicy() == .prohibited {
            NSApp.setActivationPolicy(.accessory)
        }
        openWindow(id: id)
        if #available(macOS 14, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

/// Menu-bar icon: `music.note.arrow.trianglehead.clockwise` while scrobbling, `music.note.slash`
/// when idle. Those symbols are new in macOS 26, so older systems get look-alikes drawn from
/// symbols that exist there.
enum MenuBarIcon {
    private static var cache: [Bool: NSImage] = [:]

    static func image(scrobbling: Bool) -> NSImage {
        if let cached = cache[scrobbling] { return cached }
        let name = scrobbling ? "music.note.arrow.trianglehead.clockwise" : "music.note.slash"
        let label = scrobbling ? "Scrobbling" : "Idle"
        let image = NSImage(systemSymbolName: name, accessibilityDescription: label)?
            .withSymbolConfiguration(.init(pointSize: 15, weight: .regular))
            ?? (scrobbling ? drawnScrobbling() : drawnIdle())
        image.isTemplate = true
        image.accessibilityDescription = label
        cache[scrobbling] = image
        return image
    }

    private static func symbol(_ name: String, size: CGFloat, weight: NSFont.Weight = .regular) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: size, weight: weight))
    }

    private static func drawCentered(_ image: NSImage?, in rect: NSRect, offset: NSPoint = .zero) {
        guard let image else { return }
        let s = image.size
        image.draw(in: NSRect(x: rect.midX - s.width / 2 + offset.x, y: rect.midY - s.height / 2 + offset.y,
                              width: s.width, height: s.height))
    }

    /// A small note inside a clockwise arrow, like the app icon.
    private static func drawnScrobbling() -> NSImage {
        NSImage(size: NSSize(width: 19, height: 18), flipped: false) { rect in
            drawCentered(symbol("arrow.trianglehead.clockwise", size: 16, weight: .medium), in: rect)
            drawCentered(symbol("music.note", size: 8, weight: .bold), in: rect, offset: NSPoint(x: 0, y: -0.5))
            return true
        }
    }

    /// A note with a knocked-out diagonal slash, matching SF Symbols' `.slash` style.
    private static func drawnIdle() -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            drawCentered(symbol("music.note", size: 14), in: rect)
            guard let ctx = NSGraphicsContext.current?.cgContext else { return true }
            let start = CGPoint(x: rect.minX + 3, y: rect.maxY - 2)
            let end = CGPoint(x: rect.maxX - 3, y: rect.minY + 2)
            ctx.setLineCap(.round)
            ctx.setBlendMode(.clear)
            ctx.setLineWidth(4)
            ctx.strokeLineSegments(between: [start, end])
            ctx.setBlendMode(.normal)
            ctx.setLineWidth(1.6)
            ctx.strokeLineSegments(between: [start, end])
            return true
        }
    }
}

/// Plain NSWindows for Settings / Edit — reliable for LSUIElement apps, and unlike popovers
/// they survive the menu-bar panel closing.
@MainActor
enum AuxWindow {
    private static let selectedTabKey = "selectedSettingsTab"
    private static var windows: [String: NSWindow] = [:]

    static func show<V: View>(id: String, title: String, replace: Bool = false, content: () -> V) {
        if replace, let old = windows.removeValue(forKey: id) { old.close() }
        let window = windows[id] ?? {
            let host = NSHostingController(rootView: content())
            host.sizingOptions = .preferredContentSize
            let w = NSWindow(contentViewController: host)
            w.title = title
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.isRestorable = false
            w.center()
            windows[id] = w
            return w
        }()
        present(window)
    }

    static func close(_ id: String) {
        windows.removeValue(forKey: id)?.close()
    }

    /// Standard macOS settings window: toolbar tabs, title follows the selected tab,
    /// and the most recently viewed pane is restored when reopened.
    static func showSettings(_ engine: ScrobbleEngine, tab: SettingsTab? = nil) {
        let window = windows["settings"] ?? {
            let savedIndex = UserDefaults.standard.integer(forKey: selectedTabKey)
            let initialIndex = SettingsTab.allCases.indices.contains(savedIndex) ? savedIndex : 0

            let tabs = SettingsTabController(selectedTabKey: selectedTabKey)
            tabs.tabStyle = .toolbar
            for t in SettingsTab.allCases {
                let host: NSViewController
                switch t {
                case .general: host = hosting(GeneralSettingsView().environmentObject(engine))
                case .appearance: host = hosting(AppearanceSettingsView())
                case .account: host = hosting(AccountSettingsView().environmentObject(engine))
                }
                host.title = t.title
                let item = NSTabViewItem(viewController: host)
                item.label = t.title
                item.image = NSImage(systemSymbolName: t.symbol, accessibilityDescription: t.title)
                tabs.addTabViewItem(item)
            }
            tabs.selectedTabViewItemIndex = initialIndex
            tabs.persistsSelection = true

            let w = NSWindow(contentViewController: tabs)
            w.title = tabs.tabViewItems[initialIndex].label
            w.styleMask = [.titled, .closable]
            w.toolbarStyle = .preference
            w.isReleasedWhenClosed = false
            w.isRestorable = false
            w.center()
            windows["settings"] = w
            return w
        }()
        if let tab, let tabs = window.contentViewController as? NSTabViewController {
            tabs.selectedTabViewItemIndex = tab.rawValue
            window.title = tab.title
        }
        present(window)
    }

    private static func hosting<V: View>(_ view: V) -> NSViewController {
        let host = NSHostingController(rootView: view)
        host.sizingOptions = .preferredContentSize
        return host
    }

    static func showEdit(_ target: EditTarget, engine: ScrobbleEngine) {
        guard let (track, sent) = engine.editable(target) else { return }
        let title = (target == .current && !sent) ? "Edit Current Track" : "Edit Scrobble"
        show(id: "edit", title: title, replace: true) {
            EditScrobbleView(target: target, track: track, alreadySent: sent).environmentObject(engine)
        }
    }

    static func showOnboarding(_ engine: ScrobbleEngine) {
        if let existing = windows["onboarding"], existing.isVisible {
            present(existing)
            return
        }
        windows.removeValue(forKey: "onboarding")?.close()
        let host = NSHostingController(rootView: OnboardingView().environmentObject(engine))
        host.sizingOptions = .preferredContentSize
        let w = NSWindow(contentViewController: host)
        w.title = "Welcome to Scrobblemaxx"
        w.styleMask = [.titled, .closable, .fullSizeContentView]
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.isMovableByWindowBackground = true
        w.isReleasedWhenClosed = false
        w.isRestorable = false
        w.center()
        windows["onboarding"] = w
        present(w)
    }

    /// Reliably surfaces an auxiliary window from a menu-bar popover on macOS 13–26,
    /// including when launched as an unbundled SwiftPM executable from Xcode.
    private static func present(_ window: NSWindow) {
        if NSApp.activationPolicy() == .prohibited {
            NSApp.setActivationPolicy(.accessory)
        }
        if #available(macOS 14, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
        // Cooperative activation on macOS 14+ can leave accessory windows behind the active app;
        // briefly lifting the level ensures immediate visibility without adding a Dock icon.
        window.level = .floating
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            window.level = .normal
            window.makeKeyAndOrderFront(nil)
        }
    }
}

/// Persists the selected Settings pane and keeps the window title synchronized.
private final class SettingsTabController: NSTabViewController {
    private let selectedTabKey: String
    var persistsSelection = false

    init(selectedTabKey: String) {
        self.selectedTabKey = selectedTabKey
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var selectedTabViewItemIndex: Int {
        didSet {
            guard persistsSelection, tabViewItems.indices.contains(selectedTabViewItemIndex) else { return }
            UserDefaults.standard.set(selectedTabViewItemIndex, forKey: selectedTabKey)
            if isViewLoaded {
                view.window?.title = tabViewItems[selectedTabViewItemIndex].label
            }
        }
    }
}
