#if os(iOS)
import BackgroundTasks
import ScrobblemaxxCore
import SwiftUI

enum IOSTab: Hashable {
    case scan, listens, history, settings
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
                ScanView(selectedTab: $selectedTab)
                    .tabItem {
                        Label("Scan", systemImage: "waveform.badge.magnifyingglass")
                    }
                    .badge(scanner.pendingPlays.count)
                    .tag(IOSTab.scan)

                ListensView(coordinator: scanner.coordinator)
                    .tabItem {
                        Label("Listens", systemImage: "headphones")
                    }
                    .tag(IOSTab.listens)

                HistoryView()
                    .tabItem {
                        Label("History", systemImage: "clock.arrow.circlepath")
                    }
                    .tag(IOSTab.history)

                AccountsSettingsView(onShowOnboarding: { showingOnboarding = true })
                    .tabItem {
                        Label("Settings", systemImage: "gearshape")
                    }
                    .tag(IOSTab.settings)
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
            .modifier(ScenePhaseObserver(phase: scenePhase) { newPhase in
                switch newPhase {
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
            })
        }
        .backgroundTask(.appRefresh(IOSLibraryScanner.backgroundTaskIdentifier)) {
            await scanner.scanLibrary(allowAutoSubmit: true)
            await MainActor.run {
                scheduleBackgroundScan()
            }
        }
    }

    private func scheduleBackgroundScan() {
        let request = BGAppRefreshTaskRequest(identifier: IOSLibraryScanner.backgroundTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}

private struct ScenePhaseObserver: ViewModifier {
    let phase: ScenePhase
    let action: (ScenePhase) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 17, *) {
            content.onChange(of: phase) { _, newValue in
                action(newValue)
            }
        } else {
            content.onChange(of: phase, perform: action)
        }
    }
}
#endif
