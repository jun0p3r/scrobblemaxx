import AppKit
import ScrobblemaxxCore
import ServiceManagement
import SwiftUI

/// First-run setup assistant (OOBE) guiding users through connecting a scrobbling account,
/// granting Apple Music Automation access, and configuring launch preferences.
struct OnboardingView: View {
    @EnvironmentObject var engine: ScrobbleEngine
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: Step = .welcome
    @State private var movingForward = true

    // Accounts step state
    @State private var selectedService: ScrobbleService = .listenBrainz
    @State private var lbToken = ""
    @State private var lbServerURL = ""
    @State private var lbBusy = false
    @State private var apiKey = ""
    @State private var apiSecret = ""
    @State private var lastfmBusy = false

    // Music access step state
    @State private var checkingMusic = false
    @State private var copiedGrantCommand = false

    // Ready step state
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?
    @AppStorage(AppearanceKey.showArtwork) private var showArtwork = true

    @Namespace private var glassNamespace

    private static let windowWidth: CGFloat = 520
    private static let windowHeight: CGFloat = 490
    private static let automationSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
    private static let lastfmAPIAccountURL = URL(string: "https://www.last.fm/api/account/create")
    private static let grantMusicAccessScriptURL = URL(string: "https://github.com/jun0p3r/scrobblemaxx/blob/main/scripts/grant-music-access.sh")
    private static let fullDiskAccessSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
    /// Boot args can't change while the app runs, so read them once.
    private static let automationPromptsSuppressed = MusicBridge.automationPromptsSuppressed
    /// Terminal command that runs the bundled grant script, or nil if it's missing from the bundle.
    /// The path is single-quoted so spaces or quotes in the app's location can't break the command.
    private static let grantMusicAccessCommand: String? = {
        guard let path = Bundle.main.url(forResource: "grant-music-access", withExtension: "sh")?.path else { return nil }
        return "bash '\(path.replacingOccurrences(of: "'", with: #"'\''"#))'"
    }()

    private var showsGrantScriptInstructions: Bool {
        engine.musicAccess == .denied && Self.automationPromptsSuppressed
    }

    enum Step: Int, CaseIterable {
        case welcome, accounts, musicAccess, ready

        var label: String {
            switch self {
            case .welcome: return "Welcome"
            case .accounts: return "Accounts"
            case .musicAccess: return "Music Access"
            case .ready: return "Ready"
            }
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            ambientHeaderGlow

            VStack(spacing: 0) {
                stepIndicator
                    .padding(.top, 22)
                    .padding(.bottom, 10)

                ZStack {
                    stepContent
                        .id(step)
                        .transition(stepTransition)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

                Divider()
                    .opacity(0.6)

                footerBar
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
            }
        }
        .frame(width: Self.windowWidth, height: Self.windowHeight)
        .onAppear {
            lbToken = engine.credentials.listenBrainzToken
            lbServerURL = engine.credentials.listenBrainzURL
            apiKey = engine.credentials.apiKey
            apiSecret = engine.credentials.apiSecret
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    // MARK: - Ambient backdrop & step indicator

    @ViewBuilder
    private var ambientHeaderGlow: some View {
        if !reduceTransparency {
            RadialGradient(
                colors: [Color.accentColor.opacity(0.16), Color.accentColor.opacity(0.03), .clear],
                center: .top,
                startRadius: 10,
                endRadius: 280
            )
            .frame(height: 220)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var stepIndicator: some View {
        let content = HStack(spacing: 6) {
            ForEach(Step.allCases, id: \.rawValue) { item in
                let isCurrent = item == step
                let isPast = item.rawValue < step.rawValue
                Capsule()
                    .fill(isCurrent ? Color.accentColor : (isPast ? Color.accentColor.opacity(0.45) : Color.primary.opacity(0.16)))
                    .frame(width: isCurrent ? 22 : 7, height: 7)
                    .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85), value: step)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Setup step \(step.rawValue + 1) of \(Step.allCases.count): \(step.label)")

        if #available(macOS 26, *) {
            content
                .glassEffect(.regular, in: Capsule())
        } else {
            content
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.primary.opacity(0.08)))
        }
    }

    private var stepTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let insertion: Edge = movingForward ? .trailing : .leading
        let removal: Edge = movingForward ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: insertion).combined(with: .opacity),
            removal: .move(edge: removal).combined(with: .opacity)
        )
    }

    // MARK: - Step content

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .welcome:
            welcomeStep
        case .accounts:
            accountsStep
        case .musicAccess:
            musicAccessStep
        case .ready:
            readyStep
        }
    }

    // MARK: Step 1 — Welcome

    private var welcomeStep: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 4)

            heroIcon

            VStack(spacing: 6) {
                Text("Welcome to Scrobblemaxx")
                    .font(.largeTitle.weight(.bold))
                    .multilineTextAlignment(.center)
                Text("Automatically scrobble what you play in Apple Music from your menu bar.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
            }

            VStack(alignment: .leading, spacing: 14) {
                FeatureRow(
                    symbol: "waveform.circle.fill",
                    tint: .accentColor,
                    title: "ListenBrainz & Last.fm",
                    subtitle: "Connect ListenBrainz, a self-hosted server like Maloja, Last.fm, or both at once."
                )
                FeatureRow(
                    symbol: "clock.arrow.circlepath",
                    tint: .green,
                    title: "Automatic & Offline-Ready",
                    subtitle: "Tracks playback in Music and queues scrobbles whenever you’re offline."
                )
                FeatureRow(
                    symbol: "pencil.and.outline",
                    tint: .orange,
                    title: "Fix Tags Anytime",
                    subtitle: "Edit song metadata before or after scrobbling and remember rules automatically."
                )
            }
            .padding(.horizontal, 44)
            .padding(.top, 4)

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 24)
    }

    private var heroIcon: some View {
        Group {
            if Bundle.main.bundlePath.hasSuffix(".app"), let appIcon = NSApp.applicationIconImage {
                Image(nsImage: appIcon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 76, height: 76)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.accentColor, Color.accentColor.opacity(0.72)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "music.note")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 68, height: 68)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.25), lineWidth: 1)
                )
                .shadow(color: Color.accentColor.opacity(0.28), radius: 12, y: 5)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Step 2 — Accounts

    private var accountsStep: some View {
        VStack(spacing: 16) {
            VStack(spacing: 5) {
                Text("Connect Your Account")
                    .font(.title2.weight(.bold))
                Text("Start with ListenBrainz (free, instant setup), Last.fm, or connect both.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)
            }
            .padding(.top, 6)

            Picker("Service", selection: $selectedService) {
                Text(engine.credentials.isListenBrainzLoggedIn ? "ListenBrainz ✓" : "ListenBrainz")
                    .tag(ScrobbleService.listenBrainz)
                Text(engine.credentials.isLastfmLoggedIn ? "Last.fm ✓" : "Last.fm")
                    .tag(ScrobbleService.lastfm)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 300)

            OnboardingCard(reduceTransparency: reduceTransparency) {
                if selectedService == .listenBrainz {
                    listenBrainzCardContent
                } else {
                    lastfmCardContent
                }
            }
            .padding(.horizontal, 28)

            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var listenBrainzCardContent: some View {
        if let user = engine.credentials.listenBrainzUsername, engine.credentials.isListenBrainzLoggedIn {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Connected to \(engine.listenBrainzServerDisplayName)")
                            .font(.headline)
                        Text("Signed in as \(user)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Disconnect", role: .destructive) {
                        engine.disconnectListenBrainz()
                        lbToken = ""
                    }
                }
                if !engine.credentials.listenBrainzURL.isEmpty {
                    HStack {
                        Text("Server:")
                            .foregroundStyle(.secondary)
                        Text(engine.credentials.listenBrainzURL)
                            .font(.caption.monospaced())
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                    }
                    .font(.caption)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("User Token")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    if let url = ListenBrainzClient.tokenSettingsURL {
                        Link("Get your user token…", destination: url)
                            .font(.caption)
                    }
                }

                SecureField("Paste ListenBrainz user token", text: $lbToken)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .autocorrectionDisabled()
                    .onSubmit(connectListenBrainz)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Server URL (optional)")
                        .font(.subheadline.weight(.medium))
                    TextField("https://api.listenbrainz.org", text: $lbServerURL)
                        .textFieldStyle(.roundedBorder)
                        .font(.body.monospaced())
                        .autocorrectionDisabled()
                        .onSubmit(connectListenBrainz)
                    Text("Leave blank for ListenBrainz, or enter a self-hosted server like Maloja.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    if !engine.listenBrainzStatus.isEmpty {
                        Text(engine.listenBrainzStatus)
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .lineLimit(2)
                    }
                    Spacer()
                    if lbBusy {
                        ProgressView().controlSize(.small)
                    }
                    Button("Connect") { connectListenBrainz() }
                        .buttonStyle(.borderedProminent)
                        .disabled(lbToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || lbBusy)
                }
            }
            .disabled(lbBusy)
        }
    }

    @ViewBuilder
    private var lastfmCardContent: some View {
        if let user = engine.credentials.username, engine.credentials.isLastfmLoggedIn {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connected to Last.fm")
                        .font(.headline)
                    Text("Signed in as \(user)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Log Out", role: .destructive) {
                    engine.logout()
                }
            }
        } else if engine.pendingToken != nil {
            VStack(alignment: .leading, spacing: 12) {
                Label("Approve Scrobblemaxx in your browser, then finish logging in.", systemImage: "safari")
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    if !engine.lastfmStatus.isEmpty {
                        Text(engine.lastfmStatus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    if lastfmBusy {
                        ProgressView().controlSize(.small)
                    }
                    Button("Cancel") { engine.cancelLogin() }
                    Button("Finish Login") {
                        runLastfm { await engine.finishLogin() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .disabled(lastfmBusy)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("API Credentials")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    if let url = Self.lastfmAPIAccountURL {
                        Link("API account…", destination: url)
                            .font(.caption)
                    }
                }

                TextField("32-character API key", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .autocorrectionDisabled()

                SecureField("Shared secret", text: $apiSecret)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .autocorrectionDisabled()

                Text("Existing Last.fm keys scrobble for free; new keys require Last.fm Pro.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack {
                    if !engine.lastfmStatus.isEmpty {
                        Text(engine.lastfmStatus)
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .lineLimit(2)
                    }
                    Spacer()
                    if lastfmBusy {
                        ProgressView().controlSize(.small)
                    }
                    Button("Log In with Last.fm…") {
                        engine.saveAPIKeys(key: apiKey, secret: apiSecret)
                        runLastfm { await engine.beginLogin() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || apiSecret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || lastfmBusy)
                }
            }
            .disabled(lastfmBusy)
        }
    }

    // MARK: Step 3 — Apple Music Access

    private var musicAccessStep: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 4)

            // The script instructions need the room; the card already carries a warning icon.
            if !showsGrantScriptInstructions {
                Image(systemName: musicAccessIcon)
                    .font(.system(size: 42, weight: .medium))
                    .foregroundStyle(musicAccessTint)
                    .frame(width: 72, height: 72)
                    .background(musicAccessTint.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
            }

            VStack(spacing: 5) {
                Text("Allow Apple Music Access")
                    .font(.title2.weight(.bold))
                Text("Scrobblemaxx asks Music for the exact playback time and album artwork.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)
            }

            OnboardingCard(reduceTransparency: reduceTransparency) {
                musicAccessCardContent
            }
            .padding(.horizontal, 28)

            Text("Scrobblemaxx never opens Music on its own and only reads the currently playing track.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)

            Spacer(minLength: 4)
        }
        .onAppear {
            Task { await engine.refreshMusicAccess(ask: false) }
        }
    }

    private var musicAccessIcon: String {
        switch engine.musicAccess {
        case .granted: return "checkmark.shield.fill"
        case .denied: return "exclamationmark.shield.fill"
        case .notDetermined, .musicNotRunning: return "music.note.house.fill"
        }
    }

    private var musicAccessTint: Color {
        switch engine.musicAccess {
        case .granted: return .green
        case .denied: return .orange
        case .notDetermined, .musicNotRunning: return .accentColor
        }
    }

    /// Hackintosh/OCLP: macOS denies Automation without prompting, so walk the user through
    /// running the bundled grant script themselves. The app never runs it or touches TCC.
    private var grantScriptInstructions: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                Text("macOS can’t show the permission prompt on this Mac")
                    .font(.headline)
            }
            Text("This Mac’s boot settings (common on OpenCore/Hackintosh setups) stop macOS from asking for Automation access, so Scrobblemaxx can’t appear under Privacy & Security → Automation. A script included with Scrobblemaxx can allow it instead:")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let command = Self.grantMusicAccessCommand {
                VStack(alignment: .leading, spacing: 4) {
                    Text("1. Give Terminal Full Disk Access in Privacy & Security.")
                    Text("2. Copy the command below, paste it into Terminal and press Return.")
                    Text("3. Come back here and click Check Again.")
                }
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Text(command)
                        .font(.system(.caption, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .help(command)
                    Button {
                        copyGrantCommand(command)
                    } label: {
                        Label(copiedGrantCommand ? "Copied" : "Copy Command",
                              systemImage: copiedGrantCommand ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(.borderedProminent)
                }

                Text("The script adds the same record macOS creates when you click Allow, for Scrobblemaxx controlling Music only. To undo it, turn Music off for Scrobblemaxx under Privacy & Security → Automation.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                if Self.grantMusicAccessCommand == nil {
                    Button("Show Instructions…") {
                        if let url = Self.grantMusicAccessScriptURL {
                            NSWorkspace.shared.open(url)
                        }
                    }
                } else {
                    Button("Open Full Disk Access…") {
                        if let url = Self.fullDiskAccessSettingsURL {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }
                Button("Check Again") { requestMusicAccess(ask: false) }
                    .disabled(checkingMusic)
            }
        }
    }

    private func copyGrantCommand(_ command: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
        copiedGrantCommand = true
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            copiedGrantCommand = false
        }
    }

    @ViewBuilder
    private var musicAccessCardContent: some View {
        switch engine.musicAccess {
        case .granted:
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Access Granted")
                        .font(.headline)
                    Text("Scrobblemaxx can read playback time and artwork from Music.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

        case .denied where Self.automationPromptsSuppressed:
            grantScriptInstructions

        case .denied:
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("Automation permission is currently turned off.")
                        .font(.headline)
                }
                Text("Open Privacy & Security → Automation and enable Music for Scrobblemaxx, then click Check Again.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button("Check Again") { requestMusicAccess(ask: false) }
                        .disabled(checkingMusic)
                    Button("Open System Settings…") {
                        if let url = Self.automationSettingsURL {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }

        case .musicNotRunning:
            VStack(alignment: .leading, spacing: 12) {
                Text("Music isn’t running right now")
                    .font(.headline)
                Text("macOS only shows the permission prompt while Music is open. You can open Music now to approve access, or allow it later the next time you play a song.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    if checkingMusic { ProgressView().controlSize(.small) }
                    Button("Open Music") {
                        openMusicAndRequestAccess()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(checkingMusic)
                }
            }

        case .notDetermined:
            VStack(alignment: .leading, spacing: 12) {
                Text("Ready to Request Permission")
                    .font(.headline)
                Text("Click Allow Music Access and choose Allow in the macOS prompt.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    if checkingMusic { ProgressView().controlSize(.small) }
                    Button("Allow Music Access") {
                        requestMusicAccess(ask: true)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(checkingMusic)
                }
            }
        }
    }

    // MARK: Step 4 — Ready

    private var readyStep: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 4)

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 46))
                .foregroundStyle(.green)
                .accessibilityHidden(true)

            VStack(spacing: 5) {
                Text("You’re All Set")
                    .font(.title2.weight(.bold))
                Text("Scrobblemaxx lives quietly in your menu bar while you listen.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Connected services summary pills
            HStack(spacing: 8) {
                if let lbUser = engine.credentials.listenBrainzUsername, engine.credentials.isListenBrainzLoggedIn {
                    SummaryPill(symbol: "waveform.circle.fill", text: "\(engine.listenBrainzServerDisplayName): \(lbUser)", tint: .green)
                }
                if let lfmUser = engine.credentials.username, engine.credentials.isLastfmLoggedIn {
                    SummaryPill(symbol: "person.crop.circle.fill", text: "Last.fm: \(lfmUser)", tint: .green)
                }
                if !engine.credentials.isLoggedIn {
                    SummaryPill(symbol: "person.crop.circle.badge.exclamationmark", text: "No account connected yet", tint: .orange)
                }
            }

            OnboardingCard(reduceTransparency: reduceTransparency) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Open Scrobblemaxx at login", isOn: launchAtLoginBinding)
                    if let loginItemError {
                        Label(loginItemError, systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    Divider()
                    Toggle("Show blurred album art behind the panel", isOn: $showArtwork)
                }
            }
            .padding(.horizontal, 28)

            HStack(spacing: 8) {
                Image(nsImage: MenuBarIcon.image(scrobbling: true))
                    .renderingMode(.template)
                    .foregroundStyle(.primary)
                    .accessibilityHidden(true)
                Text("Click the music note icon in your menu bar anytime to view or edit scrobbles.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 32)

            Spacer(minLength: 4)
        }
    }

    // MARK: - Footer navigation

    @ViewBuilder
    private var footerBar: some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: 12) {
                footerButtons
            }
        } else {
            footerButtons
        }
    }

    private var footerButtons: some View {
        HStack {
            if step == .welcome {
                Button("Skip Setup") {
                    finishOnboarding()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            } else {
                secondaryButton(title: "Back") {
                    go(to: Step(rawValue: step.rawValue - 1) ?? .welcome, forward: false)
                }
            }

            Spacer()

            switch step {
            case .welcome:
                primaryButton(title: "Get Started") {
                    go(to: .accounts, forward: true)
                }
            case .accounts:
                primaryButton(title: engine.credentials.isLoggedIn ? "Continue" : "Skip for Now") {
                    go(to: .musicAccess, forward: true)
                }
            case .musicAccess:
                primaryButton(title: engine.musicAccess == .granted ? "Continue" : "Set Up Later") {
                    go(to: .ready, forward: true)
                }
            case .ready:
                primaryButton(title: "Start Scrobbling") {
                    finishOnboarding()
                }
            }
        }
    }

    @ViewBuilder
    private func primaryButton(title: String, action: @escaping () -> Void) -> some View {
        let button = Button(title, action: action)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)

        if #available(macOS 26, *) {
            button
                .buttonStyle(.glassProminent)
                .glassEffectID("oobe-primary", in: glassNamespace)
        } else {
            button
                .buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    private func secondaryButton(title: String, action: @escaping () -> Void) -> some View {
        let button = Button(title, action: action)
            .controlSize(.large)

        if #available(macOS 26, *) {
            button
                .buttonStyle(.glass)
                .glassEffectID("oobe-back", in: glassNamespace)
        } else {
            button
                .buttonStyle(.bordered)
        }
    }

    // MARK: - Actions

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { on in
                do {
                    if on {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                    loginItemError = nil
                } catch {
                    loginItemError = error.localizedDescription
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                }
            }
        )
    }

    private func go(to target: Step, forward: Bool) {
        movingForward = forward
        if reduceMotion {
            step = target
        } else {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
                step = target
            }
        }
    }

    private func connectListenBrainz() {
        let trimmed = lbToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !lbBusy else { return }
        lbBusy = true
        let token = lbToken
        let url = lbServerURL
        Task {
            let ok = await engine.connectListenBrainz(token: token, serverURL: url)
            if ok {
                lbToken = engine.credentials.listenBrainzToken
                lbServerURL = engine.credentials.listenBrainzURL
            }
            lbBusy = false
        }
    }

    private func runLastfm(_ work: @escaping () async -> Void) {
        lastfmBusy = true
        Task {
            await work()
            lastfmBusy = false
        }
    }

    private func requestMusicAccess(ask: Bool) {
        checkingMusic = true
        Task {
            await engine.refreshMusicAccess(ask: ask)
            checkingMusic = false
        }
    }

    private func openMusicAndRequestAccess() {
        checkingMusic = true
        guard let musicURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Music") else {
            checkingMusic = false
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.openApplication(at: musicURL, configuration: config) { _, _ in
            Task { @MainActor in
                // Give Music a moment to finish launching before asking for Automation consent.
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                await engine.refreshMusicAccess(ask: true)
                checkingMusic = false
            }
        }
    }

    private func finishOnboarding() {
        engine.completeOnboarding()
        AuxWindow.close("onboarding")
    }
}

// MARK: - Supporting components

private struct FeatureRow: View {
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(tint)
                .frame(width: 30, alignment: .center)
                .padding(.top, 1)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct OnboardingCard<Content: View>: View {
    let reduceTransparency: Bool
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background {
                if reduceTransparency {
                    Color(nsColor: .controlBackgroundColor)
                } else {
                    shape.fill(.quaternary.opacity(0.45))
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(.primary.opacity(0.08)))
    }
}

private struct SummaryPill: View {
    let symbol: String
    let text: String
    let tint: Color

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.medium))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(tint.opacity(0.14), in: Capsule())
            .overlay(Capsule().strokeBorder(tint.opacity(0.28), lineWidth: 0.5))
    }
}
