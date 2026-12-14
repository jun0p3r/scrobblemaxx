import AppKit
import ScrobblemaxxCore
import SwiftUI

/// Appearance preferences shared by the panel and the Appearance settings tab.
enum AppearanceKey {
    static let showArtwork = "showArtworkBackground"
    static let autoDim = "autoDim"
    static let dimAmount = "dimAmount"
    static let blurRadius = "blurRadius"
}

/// Square "now playing" panel: blurred cover behind (when playing), track info on top,
/// progress in the middle, and floating account + options controls at the bottom.
struct MenuView: View {
    @EnvironmentObject var engine: ScrobbleEngine
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(AppearanceKey.showArtwork) private var showArtwork = true
    @AppStorage(AppearanceKey.autoDim) private var autoDim = true
    @AppStorage(AppearanceKey.dimAmount) private var dimAmount = 0.5
    @AppStorage(AppearanceKey.blurRadius) private var blurRadius = 6.0

    @State private var showingCard = false
    @State private var loveError: String?
    @Namespace private var glassNamespace

    static let size: CGFloat = 340
    private static let automationSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")

    var body: some View {
        ZStack {
            background

            VStack(alignment: .leading, spacing: 0) {
                trackInfo
                    .opacity(showingCard ? 0 : 1)
                Spacer(minLength: 12)
                progress
                    .opacity(showingCard ? 0 : 1)
                Spacer(minLength: 12)
                if !showingCard, !engine.status.isEmpty || !engine.queue.isEmpty {
                    statusLine.padding(.bottom, 10)
                }
                // Reserve space for the floating bottom bar so layout never shifts.
                Color.clear.frame(height: 32)
            }
            .padding(20)

            if showingCard {
                // Click outside the card to dismiss.
                (useArtwork ? Color.black.opacity(0.28) : Color.clear)
                    .contentShape(Rectangle())
                    .onTapGesture { toggleCard() }
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }

            floatingControls
        }
        .frame(width: Self.size, height: Self.size)
        .environment(\.colorScheme, useArtwork ? .dark : systemColorScheme)
        .onAppear { engine.panelOpened() }
        .onDisappear { showingCard = false }
        .onExitCommand {
            if showingCard { toggleCard() }
        }
        // Hidden keyboard shortcut so Cmd+, opens Settings while the panel is active.
        .background {
            Button("Settings") {
                showingCard = false
                AuxWindow.showSettings(engine)
            }
            .keyboardShortcut(",", modifiers: .command)
            .opacity(0)
            .accessibilityHidden(true)
        }
    }

    // MARK: Background

    private var useArtwork: Bool { showArtwork && !reduceTransparency && engine.artwork != nil }

    @ViewBuilder
    private var background: some View {
        // When artwork isn't active, leave the background clear so the system popover
        // (Liquid Glass on macOS 26+, native material on older macOS) shines through cleanly.
        if useArtwork, let art = engine.artwork {
            ZStack {
                Image(nsImage: art)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: Self.size, height: Self.size)
                    .blur(radius: blurRadius, opaque: true)
                    .clipped()
                LinearGradient(colors: scrimColors, startPoint: .top, endPoint: .bottom)
            }
            .accessibilityHidden(true)
        }
    }

    /// Darker at the top (title) and bottom (account row) so white text stays readable.
    private var scrimColors: [Color] {
        if autoDim {
            let lum = engine.artworkLuminance
            return [.black.opacity(0.45 + 0.35 * lum), .black.opacity(0.30 + 0.35 * lum), .black.opacity(0.82)]
        }
        return [.black.opacity(dimAmount), .black.opacity(dimAmount * 0.8), .black.opacity(min(1, dimAmount + 0.35))]
    }

    // MARK: Track info

    @ViewBuilder
    private var trackInfo: some View {
        if let track = engine.currentTrack {
            VStack(alignment: .leading, spacing: 4) {
                Text(track.title)
                    .font(.title.weight(.bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                Text(track.artist)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.primary.opacity(0.9))
                    .lineLimit(1)
                if let album = track.album, !album.isEmpty {
                    Text(album)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let badge = stateBadge {
                    Label(badge.text, systemImage: badge.symbol)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.primary.opacity(0.1), in: Capsule())
                        .padding(.top, 4)
                }
            }
            .foregroundStyle(.primary)
            .shadow(color: .black.opacity(useArtwork ? 0.55 : 0), radius: 4, y: 1)
            .accessibilityElement(children: .combine)
        } else {
            VStack(spacing: 10) {
                Image(systemName: "music.note")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 56, height: 56)
                    .background(.primary.opacity(0.08), in: Circle())
                    .accessibilityHidden(true)
                VStack(spacing: 3) {
                    Text("Nothing Playing")
                        .font(.title2.weight(.semibold))
                    Text("Play something in Music")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .combine)
        }
    }

    private var stateBadge: (text: String, symbol: String)? {
        if !engine.enabled { return ("Scrobbling paused", "pause.circle") }
        switch engine.playerState {
        case .playing: return nil
        case .paused: return ("Paused", "pause.fill")
        case .stopped: return ("Stopped", "stop.fill")
        }
    }

    @ViewBuilder
    private var progress: some View {
        if let track = engine.currentTrack, track.duration > 0 {
            VStack(alignment: .leading, spacing: 8) {
                LiveProgressBar(clock: engine.clock,
                                duration: track.duration,
                                marker: engine.thresholdFraction,
                                scrobbled: engine.currentScrobbled)
                    .opacity(engine.enabled ? 1 : 0.5)
                    .shadow(color: .black.opacity(useArtwork ? 0.45 : 0), radius: 3)
                if engine.musicAccess == .denied {
                    Button {
                        if let url = Self.automationSettingsURL {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        Label("Time is estimated. Allow access to Music…", systemImage: "exclamationmark.circle")
                            .font(.caption)
                    }
                    .buttonStyle(.link)
                    .foregroundStyle(.secondary)
                    .help("Open Privacy & Security → Automation and turn on Music for Scrobblemaxx")
                }
            }
        }
    }

    private var statusLine: some View {
        VStack(alignment: .leading, spacing: 3) {
            if !engine.queue.isEmpty {
                Label("\(engine.queue.count) waiting to send", systemImage: "clock.arrow.circlepath")
            }
            if !engine.status.isEmpty {
                Text(engine.status).lineLimit(2)
            }
            if let loveError {
                Label(loveError, systemImage: "heart.slash").lineLimit(2)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    // MARK: Floating controls & options card

    @ViewBuilder
    private var floatingControls: some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: 12) {
                VStack(spacing: 10) {
                    Spacer(minLength: 0)
                    if showingCard {
                        OptionsCard(close: { toggleCard() })
                            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .containerShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .glassEffectID("options-card", in: glassNamespace)
                            .glassEffectTransition(.materialize)
                            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    }
                    bottomBar
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 16)
            }
        } else {
            VStack(spacing: 10) {
                Spacer(minLength: 0)
                if showingCard {
                    OptionsCard(close: { toggleCard() })
                        .modifier(LegacyCardSurface(reduceTransparency: reduceTransparency))
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
                bottomBar
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 16)
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            if let identity = accountIdentity {
                avatar
                VStack(alignment: .leading, spacing: 1) {
                    Text(identity.name)
                        .font(.headline)
                        .lineLimit(1)
                    if let subtitle = identity.subtitle {
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .shadow(color: .black.opacity(useArtwork ? 0.45 : 0), radius: 2)
            } else {
                loginButton
            }
            Spacer()
            if let track = engine.currentTrack, engine.credentials.isLoggedIn {
                loveButton(for: track)
            }
            browserButton
            optionsTriggerButton
        }
        .padding(.horizontal, 4)
    }

    private var accountIdentity: (name: String, subtitle: String?)? {
        let lfmUser = engine.credentials.isLastfmLoggedIn ? engine.credentials.username : nil
        let lbUser = engine.credentials.isListenBrainzLoggedIn ? engine.credentials.listenBrainzUsername : nil
        switch (lfmUser, lbUser) {
        case let (lfm?, lb?):
            let name = lfm.caseInsensitiveCompare(lb) == .orderedSame ? lfm : "\(lb) · \(lfm)"
            return (name, "\(engine.listenBrainzServerDisplayName) · Last.fm")
        case let (lfm?, nil):
            return (lfm, nil)
        case let (nil, lb?):
            return (lb, engine.listenBrainzServerDisplayName)
        case (nil, nil):
            return nil
        }
    }

    @ViewBuilder
    private var loginButton: some View {
        let button = Button {
            AuxWindow.showSettings(engine, tab: .account)
        } label: {
            Label("Connect Account…", systemImage: "person.crop.circle.badge.plus")
                .font(.subheadline.weight(.medium))
        }
        if #available(macOS 26, *) {
            button
                .buttonStyle(.glass)
                .controlSize(.regular)
        } else {
            button
                .buttonStyle(.bordered)
                .controlSize(.regular)
        }
    }

    private var optionsTriggerButton: some View {
        FooterCircleButton(
            title: showingCard ? "Hide Options" : "Show Options",
            symbol: "chevron.up",
            help: "Edit, recent scrobbles, and settings",
            glassID: "options-trigger",
            namespace: glassNamespace,
            action: toggleCard
        )
        .rotationEffect(.degrees(showingCard ? 180 : 0))
    }

    private var browserButton: some View {
        FooterCircleButton(
            title: "Browse Listens",
            symbol: "music.note.list",
            help: "Browse Listens",
            glassID: "browser-trigger",
            namespace: glassNamespace,
            action: openBrowser
        )
    }

    private func loveButton(for track: Track) -> some View {
        let loved = engine.coordinator.isLoved(track)
        return FooterCircleButton(
            title: loved ? "Remove Love" : "Love",
            symbol: loved ? "heart.fill" : "heart",
            help: loved ? "Remove love from “\(track.title)”" : "Love “\(track.title)”",
            glassID: "love-trigger",
            namespace: glassNamespace
        ) {
            toggleLove(track, loved: loved)
        }
    }

    private func toggleLove(_ track: Track, loved: Bool) {
        loveError = nil
        Task {
            if let problem = await engine.coordinator.setLoved(!loved, track: track) {
                loveError = problem
            }
        }
    }

    private func openBrowser() {
        ListensWindow.open(openWindow)
    }

    private var avatar: some View {
        Group {
            if let img = engine.avatar {
                Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
            } else if engine.credentials.isListenBrainzLoggedIn && !engine.credentials.isLastfmLoggedIn {
                Image(systemName: "waveform.circle.fill")
                    .resizable()
                    .foregroundStyle(.secondary)
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 28, height: 28)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.primary.opacity(0.18)))
        .accessibilityHidden(true)
    }

    private func toggleCard() {
        if reduceMotion {
            showingCard.toggle()
        } else {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { showingCard.toggle() }
        }
    }

    static func icon(for status: HistoryItem.Status) -> String {
        switch status {
        case .queued: return "clock"
        case .sent: return "checkmark.circle.fill"
        case .resent: return "arrow.triangle.2.circlepath"
        case .ignored: return "exclamationmark.triangle.fill"
        case .rejected: return "xmark.octagon.fill"
        }
    }

    static func statusColor(for status: HistoryItem.Status) -> Color {
        switch status {
        case .queued: return .secondary
        case .sent, .resent: return .green
        case .ignored: return .orange
        case .rejected: return .red
        }
    }

    static func description(for status: HistoryItem.Status) -> String {
        switch status {
        case .queued: return "Waiting to send"
        case .sent: return "Scrobbled"
        case .resent: return "Correction sent"
        case .ignored: return "Ignored by service"
        case .rejected: return "Rejected by service"
        }
    }
}

// MARK: - Live progress

/// Observes only the playback clock, so position ticks redraw the bar and nothing else.
private struct LiveProgressBar: View {
    @ObservedObject var clock: PlaybackClock
    let duration: TimeInterval
    let marker: Double?
    let scrobbled: Bool

    var body: some View {
        TrackProgressBar(position: clock.position, duration: duration, marker: marker, scrobbled: scrobbled)
    }
}

// MARK: - Legacy surfaces (macOS 13–15)

private struct LegacyCardSurface: ViewModifier {
    let reduceTransparency: Bool

    func body(content: Content) -> some View {
        content
            .background {
                if reduceTransparency {
                    Color(nsColor: .windowBackgroundColor)
                } else {
                    Rectangle().fill(.regularMaterial)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.primary.opacity(0.12)))
            .shadow(color: .black.opacity(0.3), radius: 14, y: 6)
    }
}

struct LegacyCircleButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label
    @State private var hovering = false

    init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    var body: some View {
        Button(action: action) {
            label
                .background(.regularMaterial, in: Circle())
                .overlay(Circle().fill(.primary.opacity(hovering ? 0.1 : 0)))
                .overlay(Circle().strokeBorder(.primary.opacity(0.15)))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

// MARK: - Options card

private struct OptionsCard: View {
    @EnvironmentObject var engine: ScrobbleEngine
    @Environment(\.openWindow) private var openWindow
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            MenuRow(close: close) {
                AuxWindow.showEdit(.current, engine: engine)
            } label: { _ in
                Label("Edit Current Track…", systemImage: "pencil")
            }
            .disabled(engine.currentTrack == nil)

            MenuRow(close: close) {
                ListensWindow.open(openWindow)
            } label: { _ in
                Label("Browse Listens…", systemImage: "music.note.list")
            }

            Divider().padding(.vertical, 4).padding(.horizontal, 8)

            Text("Recent Scrobbles")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.bottom, 2)

            if engine.history.isEmpty {
                Text("Nothing scrobbled yet")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
            }

            ForEach(engine.history.prefix(3)) { item in
                MenuRow(close: close) {
                    AuxWindow.showEdit(.history(item.id), engine: engine)
                } label: { highlighted in
                    RecentRowLabel(item: item, highlighted: highlighted)
                }
                .help("Edit this scrobble")
            }

            Divider().padding(.vertical, 4).padding(.horizontal, 8)

            HStack(spacing: 4) {
                Toggle("Scrobbling", isOn: $engine.enabled)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.callout)
                Spacer()
                IconButton(icon: "gearshape", label: "Settings") {
                    close()
                    AuxWindow.showSettings(engine)
                }
                profileButton
                IconButton(icon: "power", label: "Quit Scrobblemaxx") {
                    NSApp.terminate(nil)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
        }
        .padding(6)
    }

    @ViewBuilder
    private var profileButton: some View {
        let lbURL = engine.listenBrainzProfileURL
        let lfmURL = engine.lastfmProfileURL
        if let lbURL, let lfmURL {
            ProfileMenuButton(listenBrainzName: engine.listenBrainzServerDisplayName,
                              listenBrainzURL: lbURL,
                              lastfmURL: lfmURL)
        } else if let lbURL {
            let label = engine.listenBrainzClient?.isOfficialServer == false
                ? "Open \(engine.listenBrainzServerDisplayName)"
                : "Open ListenBrainz Profile"
            IconButton(icon: "person.crop.circle", label: label) {
                NSWorkspace.shared.open(lbURL)
            }
        } else if let lfmURL {
            IconButton(icon: "person.crop.circle", label: "Open Last.fm Profile") {
                NSWorkspace.shared.open(lfmURL)
            }
        } else {
            IconButton(icon: "person.crop.circle", label: "Open Profile") {}
                .disabled(true)
        }
    }
}

/// A native menu-style row with concentric corner highlight on hover.
private struct MenuRow<Label: View>: View {
    let close: () -> Void
    let action: () -> Void
    @ViewBuilder let label: (Bool) -> Label
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    init(close: @escaping () -> Void, action: @escaping () -> Void, @ViewBuilder label: @escaping (Bool) -> Label) {
        self.close = close
        self.action = action
        self.label = label
    }

    var body: some View {
        Button {
            close()
            action()
        } label: {
            label(highlighted)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .foregroundStyle(highlighted ? .white : .primary)
                .background {
                    if highlighted {
                        rowHighlightShape
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .onHover { hovering = $0 }
    }

    private var highlighted: Bool { hovering && isEnabled }

    @ViewBuilder
    private var rowHighlightShape: some View {
        if #available(macOS 26, *) {
            ConcentricRectangle(corners: .concentric(minimum: 8), isUniform: true)
                .fill(Color.accentColor)
        } else {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.accentColor)
        }
    }
}

private struct RecentRowLabel: View {
    let item: HistoryItem
    let highlighted: Bool
    @State private var image: NSImage?
    @State private var loadedKey: String?

    var body: some View {
        HStack(spacing: 8) {
            thumb
            VStack(alignment: .leading, spacing: 1) {
                Text(item.scrobble.track.title).lineLimit(1)
                Text(item.scrobble.track.artist)
                    .font(.caption)
                    .foregroundStyle(highlighted ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Image(systemName: MenuView.icon(for: item.status))
                .font(.caption)
                .foregroundStyle(highlighted ? .white : MenuView.statusColor(for: item.status))
                .frame(width: 16)
                .accessibilityLabel(MenuView.description(for: item.status))
        }
    }

    private var thumb: some View {
        let key = ArtworkProvider.key(for: item.scrobble.track)
        let img = (loadedKey == key ? image : nil) ?? ArtworkProvider.shared.memoryCached(for: item.scrobble.track, size: .thumbnail)
        return Group {
            if let img {
                Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    Color.primary.opacity(0.08)
                    Image(systemName: "music.note").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: 26, height: 26)
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .accessibilityHidden(true)
        .task(id: key) {
            if let mem = ArtworkProvider.shared.memoryCached(for: item.scrobble.track, size: .thumbnail) {
                image = mem
                loadedKey = key
                return
            }
            let disk = await ArtworkProvider.shared.cached(for: item.scrobble.track, size: .thumbnail)
            guard !Task.isCancelled else { return }
            image = disk
            loadedKey = key
        }
    }
}

private struct IconButton: View {
    let icon: String
    let label: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body)
                .frame(width: 28, height: 24)
                .background(.primary.opacity(hovering && isEnabled ? 0.1 : 0),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .onHover { hovering = $0 }
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct ProfileMenuButton: View {
    let listenBrainzName: String
    let listenBrainzURL: URL
    let lastfmURL: URL
    @State private var hovering = false

    var body: some View {
        Menu {
            Button("Open \(listenBrainzName)") {
                NSWorkspace.shared.open(listenBrainzURL)
            }
            Button("Open Last.fm Profile") {
                NSWorkspace.shared.open(lastfmURL)
            }
        } label: {
            Image(systemName: "person.crop.circle")
                .font(.body)
                .frame(width: 28, height: 24)
                .background(.primary.opacity(hovering ? 0.1 : 0),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { hovering = $0 }
        .help("Open Profile")
        .accessibilityLabel("Open Profile")
    }
}
