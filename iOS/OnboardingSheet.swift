#if os(iOS)
import MediaPlayer
import ScrobblemaxxCore
import SwiftUI

struct OnboardingSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject var scanner: IOSLibraryScanner

    @State private var step: Step = .welcome
    @State private var selectedService: ScrobbleService = .listenBrainz
    @State private var lbToken = ""
    @State private var lbServerURL = ""
    @State private var lbBusy = false
    @State private var apiKey = ""
    @State private var apiSecret = ""
    @State private var lastfmBusy = false
    @State private var requestingMusic = false

    private var coordinator: ScrobbleCoordinator { scanner.coordinator }

    enum Step: Int, CaseIterable {
        case welcome, accounts, musicLibrary, scanMode
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                stepIndicator
                    .padding(.top, 12)
                    .padding(.bottom, 8)

                ScrollView {
                    stepBody
                        .padding(.horizontal, 24)
                        .padding(.vertical, 16)
                }

                footerBar
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if step == .welcome {
                        Button("Skip") { finish() }
                    }
                }
            }
            .onAppear {
                lbToken = coordinator.credentials.listenBrainzToken
                lbServerURL = coordinator.credentials.listenBrainzURL
                apiKey = coordinator.credentials.apiKey
                apiSecret = coordinator.credentials.apiSecret
            }
        }
    }

    @ViewBuilder
    private var stepIndicator: some View {
        let dots = HStack(spacing: 6) {
            ForEach(Step.allCases, id: \.rawValue) { item in
                Capsule()
                    .fill(item == step ? Color.accentColor : Color.primary.opacity(item.rawValue < step.rawValue ? 0.45 : 0.16))
                    .frame(width: item == step ? 22 : 7, height: 7)
                    .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85), value: step)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)

        if #available(iOS 26, *) {
            dots.glassEffect(.regular, in: Capsule())
        } else {
            dots.background(.regularMaterial, in: Capsule())
        }
    }

    @ViewBuilder
    private var stepBody: some View {
        switch step {
        case .welcome:
            VStack(spacing: 22) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(LinearGradient(colors: [Color.accentColor, Color.accentColor.opacity(0.7)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: "music.note")
                        .font(.system(size: 36, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 76, height: 76)
                .padding(.top, 8)

                VStack(spacing: 6) {
                    Text("Welcome to Scrobblemaxx")
                        .font(.title.bold())
                        .multilineTextAlignment(.center)
                    Text("Scrobble your Apple Music library plays to ListenBrainz and Last.fm.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 16) {
                    IOSFeatureRow(
                        symbol: "chart.bar.doc.horizontal",
                        tint: .accentColor,
                        title: "Play-Count Comparison",
                        subtitle: "Compares Apple Music play counts against your baseline so only finished listens are detected."
                    )
                    IOSFeatureRow(
                        symbol: "waveform.circle.fill",
                        tint: .green,
                        title: "ListenBrainz & Last.fm",
                        subtitle: "Works with ListenBrainz, self-hosted servers like Maloja, Last.fm, or both."
                    )
                    IOSFeatureRow(
                        symbol: "checklist",
                        tint: .orange,
                        title: "Review or Auto-Scrobble",
                        subtitle: "Inspect and edit detected plays before submitting, or turn on automatic scrobbling."
                    )
                }
                .padding(.top, 6)
            }

        case .accounts:
            VStack(spacing: 16) {
                VStack(spacing: 4) {
                    Text("Connect Your Account")
                        .font(.title2.bold())
                    Text("Connect ListenBrainz (free, instant), Last.fm, or both.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Picker("Service", selection: $selectedService) {
                    Text(coordinator.credentials.isListenBrainzLoggedIn ? "ListenBrainz ✓" : "ListenBrainz")
                        .tag(ScrobbleService.listenBrainz)
                    Text(coordinator.credentials.isLastfmLoggedIn ? "Last.fm ✓" : "Last.fm")
                        .tag(ScrobbleService.lastfm)
                }
                .pickerStyle(.segmented)

                if selectedService == .listenBrainz {
                    listenBrainzCard
                } else {
                    lastfmCard
                }
            }

        case .musicLibrary:
            VStack(spacing: 18) {
                Image(systemName: scanner.authorizationStatus == .authorized ? "checkmark.shield.fill" : "music.note.house.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(scanner.authorizationStatus == .authorized ? .green : .accentColor)
                    .padding(.top, 12)

                VStack(spacing: 6) {
                    Text("Allow Apple Music Access")
                        .font(.title2.bold())
                    Text("Scrobblemaxx reads play counts from your Apple Music library and creates a starting baseline so older plays aren’t scrobbled.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                if scanner.authorizationStatus == .authorized {
                    Label("Access granted & baseline ready", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                        .foregroundStyle(.green)
                } else if scanner.authorizationStatus == .denied || scanner.authorizationStatus == .restricted {
                    Button("Open iOS Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button {
                        requestingMusic = true
                        Task {
                            await scanner.requestAuthorization()
                            requestingMusic = false
                        }
                    } label: {
                        HStack {
                            if requestingMusic { ProgressView() }
                            Text("Allow & Capture Baseline")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(requestingMusic)
                }
            }

        case .scanMode:
            VStack(spacing: 18) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.green)
                    .padding(.top, 12)

                VStack(spacing: 6) {
                    Text("Choose Scan Behavior")
                        .font(.title2.bold())
                    Text("You can change this anytime in Settings.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 12) {
                    ScanModeOption(
                        selected: !scanner.autoScrobbleOnScan,
                        title: "Review Before Scrobbling (Recommended)",
                        subtitle: "Inspect detected plays, fix tags, or uncheck tracks already scrobbled from your Mac."
                    ) {
                        scanner.autoScrobbleOnScan = false
                    }
                    ScanModeOption(
                        selected: scanner.autoScrobbleOnScan,
                        title: "Auto-Scrobble on Scan",
                        subtitle: "Submit detected plays immediately whenever you scan or during background refresh."
                    ) {
                        scanner.autoScrobbleOnScan = true
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var listenBrainzCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let user = coordinator.credentials.listenBrainzUsername,
               coordinator.credentials.isListenBrainzLoggedIn {
                HStack {
                    Label("Connected as \(user)", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.headline)
                    Spacer()
                    Button("Disconnect", role: .destructive) {
                        coordinator.disconnectListenBrainz()
                        lbToken = ""
                    }
                }
            } else {
                HStack {
                    Text("User Token").font(.subheadline.weight(.medium))
                    Spacer()
                    if let url = ListenBrainzClient.tokenSettingsURL {
                        Link("Get token…", destination: url).font(.caption)
                    }
                }
                SecureField("ListenBrainz user token", text: $lbToken)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Server URL (optional, e.g. Maloja)", text: $lbServerURL)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                HStack {
                    if !coordinator.listenBrainzStatus.isEmpty {
                        Text(coordinator.listenBrainzStatus)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    if lbBusy { ProgressView() }
                    Button("Connect") {
                        lbBusy = true
                        let token = lbToken
                        let url = lbServerURL
                        Task {
                            _ = await coordinator.connectListenBrainz(token: token, serverURL: url)
                            lbBusy = false
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(lbToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || lbBusy)
                }
            }
        }
        .padding(16)
        .background(.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private var lastfmCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let user = coordinator.credentials.username,
               coordinator.credentials.isLastfmLoggedIn {
                HStack {
                    Label("Connected as \(user)", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.headline)
                    Spacer()
                    Button("Log Out", role: .destructive) {
                        coordinator.logoutLastfm()
                    }
                }
            } else if coordinator.pendingToken != nil {
                Text("Approve access in Safari, then tap Finish Login.")
                    .font(.subheadline)
                HStack {
                    Spacer()
                    Button("Cancel") { coordinator.cancelLastfmLogin() }
                    Button("Finish Login") {
                        lastfmBusy = true
                        Task {
                            _ = await coordinator.finishLastfmLogin()
                            lastfmBusy = false
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                TextField("32-character API key", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("Shared secret", text: $apiSecret)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                HStack {
                    if !coordinator.lastfmStatus.isEmpty {
                        Text(coordinator.lastfmStatus)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    if lastfmBusy { ProgressView() }
                    Button("Log In…") {
                        coordinator.saveAPIKeys(key: apiKey, secret: apiSecret)
                        lastfmBusy = true
                        Task {
                            if let url = await coordinator.beginLastfmLogin() {
                                openURL(url)
                            }
                            lastfmBusy = false
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || apiSecret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || lastfmBusy)
                }
            }
        }
        .padding(16)
        .background(.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private var footerBar: some View {
        let buttons = HStack(spacing: 12) {
            if step != .welcome {
                backButton
            }
            Spacer()
            nextButton
        }

        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 12) { buttons }
        } else {
            buttons
        }
    }

    @ViewBuilder
    private var backButton: some View {
        let btn = Button("Back") {
            step = Step(rawValue: step.rawValue - 1) ?? .welcome
        }
        .controlSize(.large)

        if #available(iOS 26, *) {
            btn.buttonStyle(.glass)
        } else {
            btn.buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    private var nextButton: some View {
        let title: String = switch step {
        case .welcome: "Get Started"
        case .accounts: coordinator.credentials.isLoggedIn ? "Continue" : "Skip for Now"
        case .musicLibrary: scanner.authorizationStatus == .authorized ? "Continue" : "Set Up Later"
        case .scanMode: "Start Scrobbling"
        }

        let btn = Button(title) {
            if step == .scanMode {
                finish()
            } else {
                step = Step(rawValue: step.rawValue + 1) ?? .scanMode
            }
        }
        .controlSize(.large)

        if #available(iOS 26, *) {
            btn.buttonStyle(.glassProminent)
        } else {
            btn.buttonStyle(.borderedProminent)
        }
    }

    private func finish() {
        coordinator.completeOnboarding()
        dismiss()
    }
}

private struct IOSFeatureRow: View {
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(tint)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct ScanModeOption: View {
    let selected: Bool
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(14)
            .background(
                selected ? Color.accentColor.opacity(0.1) : Color.secondary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }
}
#endif
