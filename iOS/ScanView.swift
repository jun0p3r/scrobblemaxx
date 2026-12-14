#if os(iOS)
import MediaPlayer
import ScrobblemaxxCore
import SwiftUI

struct ScanView: View {
    @EnvironmentObject var scanner: IOSLibraryScanner
    @Environment(\.openURL) private var openURL
    @Binding var selectedTab: IOSTab

    @State private var editingPlay: DetectedPlay?

    private var coordinator: ScrobbleCoordinator { scanner.coordinator }

    var body: some View {
        NavigationStack {
            List {
                if let track = scanner.nowPlayingTrack {
                    Section("Now Playing") {
                        NowPlayingBanner(track: track, artwork: scanner.nowPlayingArtwork, coordinator: coordinator)
                    }
                }

                if !coordinator.credentials.isLoggedIn {
                    Section {
                        HStack(spacing: 12) {
                            Image(systemName: "person.crop.circle.badge.exclamationmark")
                                .font(.title2)
                                .foregroundStyle(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("No Account Connected")
                                    .font(.headline)
                                Text("Connect ListenBrainz or Last.fm in Settings to submit scrobbles.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Connect") {
                                selectedTab = .settings
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                        .padding(.vertical, 4)
                    }
                }

                if scanner.authorizationStatus != .authorized {
                    Section {
                        authorizationCard
                    }
                } else if !scanner.pendingPlays.isEmpty {
                    Section {
                        ForEach(scanner.pendingPlays) { play in
                            DetectedPlayRow(
                                play: play,
                                artwork: scanner.artworkByPersistentID[play.persistentID],
                                onToggle: { scanner.toggleSelection(for: play.id) },
                                onEdit: { editingPlay = play }
                            )
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    scanner.discardPlay(play.id)
                                } label: {
                                    Label("Discard", systemImage: "trash")
                                }
                            }
                            .swipeActions(edge: .leading) {
                                Button {
                                    editingPlay = play
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .tint(.accentColor)
                            }
                        }
                    } header: {
                        HStack {
                            Text("Detected Plays (\(scanner.pendingPlays.count))")
                            Spacer()
                            Text("\(scanner.selectedCount) selected")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } footer: {
                        Text("Uncheck any plays already scrobbled on your Mac. Tap a track to edit its tags before scrobbling.")
                    }
                } else {
                    Section {
                        idleScanCard
                    }
                }

                if !scanner.scanMessage.isEmpty || !coordinator.status.isEmpty {
                    Section {
                        if !scanner.scanMessage.isEmpty {
                            Label(scanner.scanMessage, systemImage: "waveform")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if !coordinator.status.isEmpty {
                            Label(coordinator.status, systemImage: "exclamationmark.circle")
                                .font(.footnote)
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }
            .refreshable {
                scanner.refreshNowPlaying()
                await scanner.scanLibrary()
            }
            .safeAreaInset(edge: .bottom) {
                if !scanner.pendingPlays.isEmpty {
                    reviewActionBar
                }
            }
            .navigationTitle("Scrobblemaxx")
            .toolbar {
                if !scanner.pendingPlays.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu {
                            Button("Select All") { scanner.setAllSelected(true) }
                            Button("Deselect All") { scanner.setAllSelected(false) }
                            Divider()
                            Button("Discard All", role: .destructive) {
                                scanner.discardAllPending()
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel("Selection options")
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task {
                            scanner.refreshNowPlaying()
                            await scanner.scanLibrary()
                        }
                    } label: {
                        if scanner.isScanning {
                            ProgressView()
                        } else {
                            Label("Scan Library", systemImage: "arrow.clockwise")
                        }
                    }
                    .disabled(scanner.isScanning)
                }
            }
            .sheet(item: $editingPlay) { play in
                EditScrobbleSheet(mode: .pendingPlay(play))
            }
        }
    }

    // MARK: - Subviews

    private var authorizationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Apple Music Library Access", systemImage: "music.note.house.fill")
                .font(.headline)
            Text(
                scanner.authorizationStatus == .denied || scanner.authorizationStatus == .restricted
                    ? "Media & Apple Music access is turned off. Enable it in iOS Settings so Scrobblemaxx can compare library play counts."
                    : "Allow access to your Apple Music library so Scrobblemaxx can compare play counts and detect completed listens."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)

            HStack {
                Spacer()
                if scanner.authorizationStatus == .denied || scanner.authorizationStatus == .restricted {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button("Allow Access") {
                        Task { await scanner.requestAuthorization() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private var idleScanCard: some View {
        VStack(spacing: 12) {
            Image(systemName: scanner.hasBaseline ? "checkmark.circle" : "waveform.badge.magnifyingglass")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .padding(.top, 8)

            Text(scanner.hasBaseline ? "All Caught Up" : "Ready to Scan")
                .font(.headline)

            if let lastScan = scanner.lastScanDate {
                Text("Last scanned \(lastScan, style: .relative) ago. Pull down or tap Scan to check for new Apple Music plays.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("Tap Scan Library to record your starting play-count baseline.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            scanButton
                .padding(.top, 4)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var scanButton: some View {
        let button = Button {
            Task {
                scanner.refreshNowPlaying()
                await scanner.scanLibrary()
            }
        } label: {
            Label(scanner.hasBaseline ? "Scan Library" : "Create Baseline", systemImage: "arrow.clockwise")
        }
        .disabled(scanner.isScanning)

        if #available(iOS 26, *) {
            button.buttonStyle(.glassProminent)
        } else {
            button.buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    private var reviewActionBar: some View {
        let content = HStack(spacing: 12) {
            let clearButton = Button("Discard") {
                scanner.discardAllPending()
            }
            .disabled(scanner.isSubmitting)

            let submitButton = Button {
                Task { await scanner.submitSelectedPlays() }
            } label: {
                HStack(spacing: 6) {
                    if scanner.isSubmitting {
                        ProgressView().controlSize(.small)
                    }
                    Text(submitButtonTitle)
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
            }
            .disabled(scanner.isSubmitting || (!coordinator.credentials.isLoggedIn && scanner.selectedCount > 0))

            if #available(iOS 26, *) {
                clearButton
                    .buttonStyle(.glass)
                    .controlSize(.large)
                submitButton
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
            } else {
                clearButton
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                submitButton
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)

        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 12) {
                content
            }
        } else {
            content
                .background(.regularMaterial)
        }
    }

    private var submitButtonTitle: String {
        let count = scanner.selectedCount
        if count == 0 {
            return "Mark All Skipped"
        }
        return "Scrobble \(count) \(count == 1 ? "Play" : "Plays")"
    }
}

private struct NowPlayingBanner: View {
    let track: Track
    let artwork: UIImage?
    @ObservedObject var coordinator: ScrobbleCoordinator
    @State private var loveError: String?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    ZStack {
                        Color.secondary.opacity(0.15)
                        Image(systemName: "music.note")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.headline)
                    .lineLimit(1)
                Text(track.artist)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if let album = track.album, !album.isEmpty {
                    Text(album)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
            Spacer()
            if coordinator.credentials.isLoggedIn {
                let loved = coordinator.isLoved(track)
                Button(loved ? "Remove Love" : "Love", systemImage: loved ? "heart.fill" : "heart") {
                    toggleLove(loved: loved)
                }
                .labelStyle(.iconOnly)
                .font(.title3)
                .foregroundStyle(loved ? Color.pink : Color.secondary)
                .buttonStyle(.borderless)
                .frame(minWidth: 44, minHeight: 44)
                .sensoryFeedback(.success, trigger: loved)
            } else {
                Image(systemName: "waveform")
                    .foregroundStyle(Color.accentColor)
                    .accessibilityLabel("Currently playing")
            }
        }
        .padding(.vertical, 2)
        .errorAlert("Couldn't Love Track", message: $loveError)
    }

    private func toggleLove(loved: Bool) {
        Task {
            loveError = await coordinator.setLoved(!loved, track: track)
        }
    }
}

private struct DetectedPlayRow: View {
    let play: DetectedPlay
    let artwork: UIImage?
    let onToggle: () -> Void
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: play.isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(play.isSelected ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(play.isSelected ? "Selected for scrobbling" : "Skipped")

            Button(action: onEdit) {
                HStack(spacing: 10) {
                    Group {
                        if let artwork {
                            Image(uiImage: artwork)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            ZStack {
                                Color.secondary.opacity(0.12)
                                Image(systemName: "music.note")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(play.scrobble.track.title)
                            .font(.body.weight(.medium))
                            .lineLimit(1)
                        Text(play.scrobble.track.artist)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(play.date, style: .relative)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(play.isSelected ? 1 : 0.5)
        }
    }
}
#endif
