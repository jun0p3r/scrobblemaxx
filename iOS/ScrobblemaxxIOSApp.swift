#if os(iOS)
import BackgroundTasks
import ScrobblemaxxCore
import SwiftUI

enum IOSTab: Hashable {
    case scan, listens, browse, history, settings
}

@main
struct ScrobblemaxxIOSApp: App {
    @StateObject private var scanner = IOSLibraryScanner()
    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedTab: IOSTab = .scan
    @State private var showingOnboarding = false

    var body: some Scene {
        WindowGroup {
            TabView(selection: $selectedTab) {
                Tab("Scan", systemImage: "waveform.badge.magnifyingglass", value: .scan) {
                    ScanView(selectedTab: $selectedTab)
                }
                .badge(scanner.pendingPlays.count)

                Tab("Listens", systemImage: "headphones", value: .listens) {
                    ListensView(coordinator: scanner.coordinator)
                }

                Tab("Browse", systemImage: "square.grid.2x2", value: .browse) {
                    BrowseView(coordinator: scanner.coordinator, openSettings: showSettings)
                }

                Tab("History", systemImage: "clock.arrow.circlepath", value: .history) {
                    HistoryView()
                }

                Tab("Settings", systemImage: "gearshape", value: .settings) {
                    AccountsSettingsView(onShowOnboarding: { showingOnboarding = true })
                }
            }
            .environmentObject(scanner)
            .onAppear {
                if !scanner.coordinator.hasCompletedOnboarding {
                    showingOnboarding = true
                }
            }
            .sheet(isPresented: $showingOnboarding) {
                OnboardingSheet()
                    .environmentObject(scanner)
                    .interactiveDismissDisabled(!scanner.coordinator.hasCompletedOnboarding)
            }
            .onChange(of: scenePhase) { _, newPhase in
                handleScenePhase(newPhase)
            }
        }
        .backgroundTask(.appRefresh(IOSLibraryScanner.backgroundTaskIdentifier)) {
            await scanner.scanLibrary(allowAutoSubmit: true)
            await MainActor.run {
                scheduleBackgroundScan()
            }
        }
    }

    /// Refreshes Now Playing (and scans, if enabled) on foreground; schedules a scan on background.
    private func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            scanner.refreshNowPlaying()
            if scanner.scanOnForeground && scanner.authorizationStatus == .authorized {
                Task { await scanner.scanLibrary() }
            }
        case .background:
            scheduleBackgroundScan()
        default:
            break
        }
    }

    private func showSettings() {
        selectedTab = .settings
    }

    private func scheduleBackgroundScan() {
        let request = BGAppRefreshTaskRequest(identifier: IOSLibraryScanner.backgroundTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
#endif
