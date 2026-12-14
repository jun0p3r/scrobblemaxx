import AppKit
import ScrobblemaxxCore
import ServiceManagement
import SwiftUI

enum SettingsTab: Int, CaseIterable {
    case general, appearance, account

    var title: String {
        switch self {
        case .general: return "General"
        case .appearance: return "Appearance"
        case .account: return "Accounts"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .appearance: return "paintbrush"
        case .account: return "person.crop.circle"
        }
    }
}

private let settingsWidth: CGFloat = 480

// MARK: - General

struct GeneralSettingsView: View {
    @EnvironmentObject var engine: ScrobbleEngine
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { setLaunchAtLogin($0) }
        )
    }

    private var percent: Binding<Double> {
        Binding(
            get: { (engine.scrobblePercent * 100).rounded() },
            set: { engine.scrobblePercent = min(max($0.rounded(), 0), 100) / 100 }
        )
    }

    var body: some View {
        Form {
            Section {
                Toggle("Scrobble tracks played in Music", isOn: $engine.enabled)
                Toggle("Open at login", isOn: launchAtLoginBinding)
                if let loginItemError {
                    Label(loginItemError, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section {
                LabeledContent("Scrobble at") {
                    HStack(spacing: 8) {
                        ScrobblePointSlider(value: percent)
                            .frame(minWidth: 160)
                        Text("\(Int(percent.wrappedValue))%")
                            .monospacedDigit()
                            .frame(width: 38, alignment: .trailing)
                        Stepper("Scrobble percentage", value: percent, in: 0...100, step: 1)
                            .labelsHidden()
                    }
                }
                Toggle("Or after 4 minutes, whichever comes first", isOn: $engine.capAtFourMinutes)
                CleanUpTitlesToggle(coordinator: engine.coordinator,
                                    title: "Remove “Remastered” and similar tags from titles")
            } header: {
                Text("Scrobble Point")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if engine.scrobblePercent < 0.5 {
                        Label("Scrobbling guidelines ask for at least half the track (or 4 minutes).",
                              systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
                .font(.caption)
                .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                HStack {
                    Text("Setup Assistant")
                    Spacer()
                    Button("Open Setup Assistant…") {
                        AuxWindow.showOnboarding(engine)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: settingsWidth)
        .fixedSize()
        .onAppear {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private func setLaunchAtLogin(_ on: Bool) {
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
}

/// Whole-percent slider with tick marks every 10%. Uses SwiftUI's native ticked `Slider`
/// on macOS 26+ and falls back to `NSSlider` on older macOS releases.
private struct ScrobblePointSlider: View {
    @Binding var value: Double   // 0...100

    var body: some View {
        if #available(macOS 26, *) {
            Slider(value: $value, in: 0...100, step: 1) {
                Text("Scrobble percentage")
            } tick: { tickValue in
                Int(tickValue.rounded()).isMultiple(of: 10) ? SliderTick(tickValue) : nil
            }
            .labelsHidden()
            .accessibilityValue("\(Int(value.rounded())) percent")
        } else {
            LegacySnappingSlider(value: $value)
        }
    }
}

/// Fallback `NSSlider` with tick marks every 10% for macOS 13–15.
private struct LegacySnappingSlider: NSViewRepresentable {
    @Binding var value: Double   // 0...100

    func makeNSView(context: Context) -> NSSlider {
        let slider = NSSlider(value: value, minValue: 0, maxValue: 100,
                              target: context.coordinator, action: #selector(Coordinator.changed(_:)))
        slider.numberOfTickMarks = 11
        slider.tickMarkPosition = .below
        slider.allowsTickMarkValuesOnly = false
        slider.isContinuous = true
        slider.setAccessibilityLabel("Scrobble percentage")
        return slider
    }

    func updateNSView(_ slider: NSSlider, context: Context) {
        context.coordinator.parent = self
        if slider.doubleValue != value { slider.doubleValue = value }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject {
        var parent: LegacySnappingSlider
        init(_ parent: LegacySnappingSlider) { self.parent = parent }

        @objc func changed(_ slider: NSSlider) {
            let snapped = slider.doubleValue.rounded()
            slider.doubleValue = snapped
            if snapped != parent.value { parent.value = snapped }
        }
    }
}

// MARK: - Appearance

struct AppearanceSettingsView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @AppStorage(AppearanceKey.showArtwork) private var showArtwork = true
    @AppStorage(AppearanceKey.autoDim) private var autoDim = true
    @AppStorage(AppearanceKey.dimAmount) private var dimAmount = 0.5
    @AppStorage(AppearanceKey.blurRadius) private var blurRadius = 6.0

    private var isDefault: Bool {
        showArtwork && autoDim && abs(dimAmount - 0.5) < 0.001 && abs(blurRadius - 6.0) < 0.001
    }

    var body: some View {
        Form {
            Section {
                Toggle("Show album art behind the panel", isOn: $showArtwork)
                Toggle("Adjust dimming automatically", isOn: $autoDim)
                    .disabled(!showArtwork)
                LabeledContent("Dimming") {
                    HStack(spacing: 8) {
                        Slider(value: $dimAmount, in: 0...1) {
                            Text("Dimming")
                        } minimumValueLabel: {
                            Image(systemName: "sun.max")
                        } maximumValueLabel: {
                            Image(systemName: "moon")
                        }
                        .labelsHidden()
                        Text("\(Int((dimAmount * 100).rounded()))%")
                            .monospacedDigit()
                            .frame(width: 42, alignment: .trailing)
                    }
                }
                .disabled(!showArtwork || autoDim)
                LabeledContent("Blur") {
                    HStack(spacing: 8) {
                        Slider(value: $blurRadius, in: 0...30) {
                            Text("Blur")
                        } minimumValueLabel: {
                            Image(systemName: "circle")
                        } maximumValueLabel: {
                            Image(systemName: "circle.dotted")
                        }
                        .labelsHidden()
                        Text("\(Int(blurRadius.rounded())) pt")
                            .monospacedDigit()
                            .frame(width: 42, alignment: .trailing)
                    }
                }
                .disabled(!showArtwork)
            } header: {
                Text("Background")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if reduceTransparency {
                        Label("Album art backgrounds are hidden while Reduce Transparency is enabled in System Settings.",
                              systemImage: "accessibility")
                    }
                    Text(autoDim
                         ? "Bright artwork is darkened more so text stays readable."
                         : "Higher dimming makes text easier to read over bright artwork.")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                HStack {
                    Spacer()
                    Button("Restore Defaults") {
                        showArtwork = true
                        autoDim = true
                        dimAmount = 0.5
                        blurRadius = 6
                    }
                    .disabled(isDefault)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: settingsWidth)
        .fixedSize()
    }
}

// MARK: - Accounts

struct AccountSettingsView: View {
    @EnvironmentObject var engine: ScrobbleEngine

    // ListenBrainz
    @State private var lbToken = ""
    @State private var lbServerURL = ""
    @State private var lbBusy = false

    // Last.fm
    @State private var apiKey = ""
    @State private var apiSecret = ""
    @State private var lastfmBusy = false
    @State private var showLastfmCredentials = false

    private static let apiAccountURL = URL(string: "https://www.last.fm/api/account/create")

    private var canConnectListenBrainz: Bool {
        !lbToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !lbBusy
    }

    private var canLoginLastfm: Bool {
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !apiSecret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !lastfmBusy
    }

    var body: some View {
        Form {
            listenBrainzSection
            lastfmSection
        }
        .formStyle(.grouped)
        .frame(width: settingsWidth)
        .fixedSize()
        .onAppear {
            lbToken = engine.credentials.listenBrainzToken
            lbServerURL = engine.credentials.listenBrainzURL
            apiKey = engine.credentials.apiKey
            apiSecret = engine.credentials.apiSecret
            showLastfmCredentials = !engine.credentials.isLastfmLoggedIn
        }
        .onDisappear(perform: saveKeys)
    }

    // MARK: ListenBrainz Section

    private var listenBrainzSection: some View {
        Section {
            if let user = engine.credentials.listenBrainzUsername, engine.credentials.isListenBrainzLoggedIn {
                LabeledContent("Connected as") {
                    HStack(spacing: 10) {
                        Image(systemName: "waveform.circle.fill")
                            .resizable()
                            .frame(width: 22, height: 22)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(user)
                            .fontWeight(.semibold)
                            .lineLimit(1)
                        if let url = engine.listenBrainzProfileURL {
                            Button(engine.listenBrainzClient?.isOfficialServer == false ? "Open" : "Profile") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        Button("Disconnect", role: .destructive) {
                            engine.disconnectListenBrainz()
                            lbToken = ""
                        }
                    }
                }
                if !engine.credentials.listenBrainzURL.isEmpty {
                    LabeledContent("Server") {
                        Text(engine.credentials.listenBrainzURL)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            } else {
                SecureField("User token", text: $lbToken, prompt: Text("ListenBrainz user token"))
                    .font(.body.monospaced())
                    .autocorrectionDisabled()
                    .onSubmit(connectListenBrainz)
                TextField("Server URL", text: $lbServerURL, prompt: Text("https://api.listenbrainz.org (optional)"))
                    .font(.body.monospaced())
                    .autocorrectionDisabled()
                    .onSubmit(connectListenBrainz)
                LabeledContent("Status") {
                    HStack(spacing: 8) {
                        if lbBusy {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Button("Connect") {
                            connectListenBrainz()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!canConnectListenBrainz)
                    }
                }
            }

            if !engine.listenBrainzStatus.isEmpty {
                Text(engine.listenBrainzStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } header: {
            Text("ListenBrainz")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Stored in your Keychain. Leave Server URL blank for ListenBrainz, or enter a self-hosted server (e.g. Maloja).")
                    Spacer(minLength: 8)
                    if let url = ListenBrainzClient.tokenSettingsURL {
                        Link("Get user token…", destination: url)
                            .fixedSize()
                    }
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .disabled(lbBusy)
    }

    // MARK: Last.fm Section

    private var lastfmSection: some View {
        Section {
            if let user = engine.credentials.username, engine.credentials.isLastfmLoggedIn {
                LabeledContent("Logged in as") {
                    HStack(spacing: 10) {
                        userAvatar
                        Text(user)
                            .fontWeight(.semibold)
                            .lineLimit(1)
                        if let url = engine.lastfmProfileURL {
                            Button("Profile") { NSWorkspace.shared.open(url) }
                        }
                        Button("Log Out", role: .destructive) {
                            engine.logout()
                            showLastfmCredentials = true
                        }
                    }
                }
            } else if engine.pendingToken != nil {
                LabeledContent("Approve access in your browser") {
                    HStack(spacing: 8) {
                        if lastfmBusy {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Button("Cancel") { engine.cancelLogin() }
                        Button("Finish Login") { runLastfm { await engine.finishLogin() } }
                            .buttonStyle(.borderedProminent)
                    }
                }
            } else {
                LabeledContent("Status") {
                    HStack(spacing: 8) {
                        if lastfmBusy {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Button("Log In with Last.fm…") {
                            saveKeys()
                            runLastfm { await engine.beginLogin() }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!canLoginLastfm)
                    }
                }
            }

            if engine.credentials.isLastfmLoggedIn {
                DisclosureGroup("API Credentials", isExpanded: $showLastfmCredentials) {
                    lastfmCredentialFields
                }
            } else {
                lastfmCredentialFields
            }

            if !engine.lastfmStatus.isEmpty {
                Text(engine.lastfmStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } header: {
            Text("Last.fm")
        } footer: {
            HStack {
                Text("Existing keys scrobble for free; new Last.fm API keys require Last.fm Pro.")
                Spacer(minLength: 8)
                if let url = Self.apiAccountURL {
                    Link("API account…", destination: url)
                        .fixedSize()
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .disabled(lastfmBusy)
    }

    @ViewBuilder
    private var lastfmCredentialFields: some View {
        TextField("API key", text: $apiKey, prompt: Text("32-character API key"))
            .font(.body.monospaced())
            .autocorrectionDisabled()
            .onSubmit(saveKeys)
        SecureField("Shared secret", text: $apiSecret, prompt: Text("Shared secret"))
            .font(.body.monospaced())
            .autocorrectionDisabled()
            .onSubmit(saveKeys)
    }

    private var userAvatar: some View {
        Group {
            if let img = engine.avatar {
                Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 22, height: 22)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private func connectListenBrainz() {
        guard canConnectListenBrainz else { return }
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

    private func saveKeys() {
        guard !apiKey.isEmpty, !apiSecret.isEmpty else { return }
        engine.saveAPIKeys(key: apiKey, secret: apiSecret)
    }

    private func runLastfm(_ work: @escaping () async -> Void) {
        lastfmBusy = true
        Task {
            await work()
            lastfmBusy = false
        }
    }
}
