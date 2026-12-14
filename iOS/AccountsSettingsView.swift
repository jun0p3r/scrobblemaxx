#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

struct AccountsSettingsView: View {
    @EnvironmentObject var scanner: IOSLibraryScanner
    @Environment(\.openURL) private var openURL
    let onShowOnboarding: () -> Void

    // ListenBrainz
    @State private var lbToken = ""
    @State private var lbServerURL = ""
    @State private var lbBusy = false

    // Last.fm
    @State private var apiKey = ""
    @State private var apiSecret = ""
    @State private var lastfmBusy = false
    @State private var confirmResetBaseline = false
    @State private var reminderError: String?

    private var coordinator: ScrobbleCoordinator { scanner.coordinator }

    var body: some View {
        NavigationStack {
            Form {
                listenBrainzSection
                lastfmSection
                scanningSection
            }
            .navigationTitle("Settings")
            .errorAlert("Notifications Are Off", message: $reminderError)
            .onAppear {
                lbToken = coordinator.credentials.listenBrainzToken
                lbServerURL = coordinator.credentials.listenBrainzURL
                apiKey = coordinator.credentials.apiKey
                apiSecret = coordinator.credentials.apiSecret
            }
            .confirmationDialog(
                "Reset Play Count Baseline?",
                isPresented: $confirmResetBaseline,
                titleVisibility: .visible
            ) {
                Button("Reset Baseline", role: .destructive) {
                    Task { await scanner.resetBaseline() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears any pending plays and records your current Apple Music play counts as the new starting point.")
            }
        }
    }

    // MARK: - ListenBrainz

    private var listenBrainzSection: some View {
        Section {
            if let user = coordinator.credentials.listenBrainzUsername,
               coordinator.credentials.isListenBrainzLoggedIn {
                HStack {
                    Label(user, systemImage: "waveform.circle.fill")
                        .fontWeight(.semibold)
                    Spacer()
                    if let url = coordinator.listenBrainzProfileURL {
                        Button(coordinator.listenBrainzClient?.isOfficialServer == false ? "Open" : "Profile") {
                            openURL(url)
                        }
                    }
                }
                if !coordinator.credentials.listenBrainzURL.isEmpty {
                    LabeledContent("Server") {
                        Text(coordinator.credentials.listenBrainzURL)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                Button("Disconnect ListenBrainz", role: .destructive) {
                    coordinator.disconnectListenBrainz()
                    lbToken = ""
                }
            } else {
                SecureField("User token", text: $lbToken)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Server URL (optional)", text: $lbServerURL)
                    .font(.body.monospaced())
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                HStack {
                    if lbBusy { ProgressView() }
                    Button("Connect ListenBrainz") {
                        connectListenBrainz()
                    }
                    .disabled(lbToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || lbBusy)
                }
                if let url = ListenBrainzClient.tokenSettingsURL {
                    Link("Get your user token…", destination: url)
                }
            }

            if !coordinator.listenBrainzStatus.isEmpty {
                Text(coordinator.listenBrainzStatus)
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("ListenBrainz")
        } footer: {
            Text("Stored in your Keychain. Leave Server URL blank for ListenBrainz, or enter a self-hosted server such as Maloja.")
        }
        .disabled(lbBusy)
    }

    // MARK: - Last.fm

    private var lastfmSection: some View {
        Section {
            if let user = coordinator.credentials.username,
               coordinator.credentials.isLastfmLoggedIn {
                HStack {
                    Label(user, systemImage: "person.crop.circle.fill")
                        .fontWeight(.semibold)
                    Spacer()
                    if let url = coordinator.lastfmProfileURL {
                        Button("Profile") { openURL(url) }
                    }
                }
                Button("Log Out of Last.fm", role: .destructive) {
                    coordinator.logoutLastfm()
                }
            } else if coordinator.pendingToken != nil {
                Text("Approve access in Safari, then return here and tap Finish Login.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                HStack {
                    if lastfmBusy { ProgressView() }
                    Button("Finish Login") {
                        runLastfm { _ = await coordinator.finishLastfmLogin() }
                    }
                    .fontWeight(.semibold)
                }
                Button("Cancel Login", role: .cancel) {
                    coordinator.cancelLastfmLogin()
                }
            } else {
                TextField("32-character API key", text: $apiKey)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("Shared secret", text: $apiSecret)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                HStack {
                    if lastfmBusy { ProgressView() }
                    Button("Log In with Last.fm…") {
                        coordinator.saveAPIKeys(key: apiKey, secret: apiSecret)
                        runLastfm {
                            if let url = await coordinator.beginLastfmLogin() {
                                openURL(url)
                            }
                        }
                    }
                    .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || apiSecret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || lastfmBusy)
                }
                if let url = LastfmClient.apiAccountURL {
                    Link("Last.fm API account…", destination: url)
                }
            }

            if !coordinator.lastfmStatus.isEmpty {
                Text(coordinator.lastfmStatus)
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("Last.fm")
        } footer: {
            Text("Existing Last.fm keys scrobble for free; new Last.fm API keys require Last.fm Pro.")
        }
        .disabled(lastfmBusy)
    }

    /// Turning reminders on asks for notification permission, so the toggle goes through the
    /// scanner instead of binding to a stored value directly.
    private var scanRemindersBinding: Binding<Bool> {
        Binding {
            scanner.scanRemindersEnabled
        } set: { enabled in
            Task {
                if await !scanner.setScanReminders(enabled) {
                    reminderError = String(localized: "Allow notifications for Scrobblemaxx in the Settings app to get scan reminders.")
                }
            }
        }
    }

    // MARK: - Scanning Preferences

    private var scanningSection: some View {
        Section {
            Toggle("Auto-scrobble on scan", isOn: $scanner.autoScrobbleOnScan)
            Toggle("Scan when opening app", isOn: $scanner.scanOnForeground)
            Toggle("Remind me to scan", isOn: scanRemindersBinding)
            Button("Reset Play Count Baseline") {
                confirmResetBaseline = true
            }
            .disabled(scanner.authorizationStatus != .authorized || scanner.isScanning)
            Button("Open Setup Assistant…", action: onShowOnboarding)
        } header: {
            Text("Play-Count Scanning")
        } footer: {
            Text(
                scanner.autoScrobbleOnScan
                    ? "Detected library plays are submitted immediately on scan and during background refresh. Leave off if you also scrobble from a Mac and want to uncheck synced plays first."
                    : "Detected library plays wait in the Scan tab so you can edit tags or uncheck plays already scrobbled from another device."
            )
        }
    }

    // MARK: - Helpers

    private func connectListenBrainz() {
        lbBusy = true
        let token = lbToken
        let url = lbServerURL
        Task {
            let ok = await coordinator.connectListenBrainz(token: token, serverURL: url)
            if ok {
                lbToken = coordinator.credentials.listenBrainzToken
                lbServerURL = coordinator.credentials.listenBrainzURL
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
}
#endif
