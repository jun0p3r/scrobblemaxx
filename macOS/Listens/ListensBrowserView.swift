import ScrobblemaxxCore
import SwiftUI

/// The Listens browser window: a sidebar of ListenBrainz destinations and a Listens pane that
/// switches between a sortable table ("list") and large artwork rows ("fat").
struct ListensBrowserView: View {
    @EnvironmentObject var engine: ScrobbleEngine
    @StateObject private var model: ListensBrowserModel

    @AppStorage("listensViewMode") private var viewMode: ListensViewMode = .list
    /// What the sidebar list has selected. It can briefly become `nil` (for example when the
    /// window gains or loses focus), so the detail pane follows `page` instead.
    @State private var selection: BrowserPage?
    /// The page on screen. Only changes for a real selection or back/forward.
    /// Stored so the window reopens on the page you last had open.
    @AppStorage("listens.lastPage") private var page: BrowserPage = .listens
    @State private var cache = PageDataCache()
    @State private var reloadToken = 0
    @State private var backStack: [BrowserPage] = []
    @State private var forwardStack: [BrowserPage] = []
    @State private var navigating = false
    @State private var addingListen = false

    init(coordinator: ScrobbleCoordinator) {
        _model = StateObject(wrappedValue: ListensBrowserModel(coordinator: coordinator))
    }

    init(model: ListensBrowserModel) {
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        NavigationSplitView {
            BrowserSidebar(selection: $selection, sourceName: model.sourceName, listenCount: model.totalCount)
                .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 300)
        } detail: {
            if page == .listens {
                ListensPane(model: model, viewMode: viewMode, onEdit: edit)
            } else {
                NavigationStack {
                    PageRouter(page: page, session: model.coordinator.listenBrainzSession,
                               openSettings: openAccountSettings)
                }
                .id("\(page.rawValue)-\(reloadToken)")
            }
        }
        .environment(\.pageDataCache, cache)
        .navigationTitle(page.title)
        .navigationSubtitle(page == .listens ? Text("^[\(model.totalCount) Song](inflect: true)") : Text(""))
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button(action: goBack) { Label("Back", systemImage: "chevron.left") }
                    .disabled(backStack.isEmpty)
                Button(action: goForward) { Label("Forward", systemImage: "chevron.right") }
                    .disabled(forwardStack.isEmpty)
            }
            ToolbarItem(placement: .primaryAction) {
                Picker("View", selection: $viewMode) {
                    Label("List", systemImage: "list.bullet").tag(ListensViewMode.list)
                    Label("Artwork", systemImage: "rectangle.grid.1x2").tag(ListensViewMode.fat)
                }
                .pickerStyle(.segmented)
                .help("Show listens as a list or with artwork")
                .disabled(page != .listens)
            }
            ToolbarItem(placement: .primaryAction) {
                ListensFilterMenu(model: model, canSendWaiting: !engine.queue.isEmpty)
                    .disabled(page != .listens)
            }
            ToolbarItem(placement: .primaryAction) {
                Button(action: reloadPage) { Label("Reload", systemImage: "arrow.clockwise") }
                    .keyboardShortcut("r")
                    .help("Reload this page from \(model.sourceName)")
            }
            ToolbarItem(placement: .primaryAction) {
                Button(action: showAddListen) { Label("Add Listen", systemImage: "plus") }
                    .help("Add a listen by hand")
                    .disabled(model.coordinator.activeServices.isEmpty)
            }
        }
        .searchable(text: $model.searchText, placement: .toolbar)
        .sheet(isPresented: $addingListen) {
            AddListenView(onAdd: model.addListen)
        }
        .errorAlert("Couldn't Update \(model.sourceName)", message: $model.alertMessage)
        .task { await model.reload() }
        .onChange(of: model.coordinator.listenBrainzAccountID) { _ in
            // Pages cached for the previous account must not be shown for the new one.
            cache.removeAll()
            reloadToken += 1
        }
        .onAppear {
            // Highlight the restored page in the sidebar.
            selection = page
        }
        .onChange(of: selection) { newValue in
            followSelection(newValue)
        }
        .onChange(of: page) { [page] newValue in
            recordNavigation(from: page, to: newValue)
            if selection != newValue { selection = newValue }
        }
        .frame(minWidth: 760, minHeight: 400)
    }

    private func edit(_ entry: ListenEntry) {
        guard let id = entry.historyID else { return }
        AuxWindow.showEdit(.history(id), engine: engine)
    }

    private func openAccountSettings() {
        AuxWindow.showSettings(engine, tab: .account)
    }

    private func showAddListen() {
        addingListen = true
    }

    /// Shows the newly selected page, or puts the selection back if the sidebar cleared it.
    private func followSelection(_ newValue: BrowserPage?) {
        if let newValue {
            if newValue != page { page = newValue }
        } else {
            selection = page
        }
    }

    /// Fetches the current page again, ignoring anything cached.
    private func reloadPage() {
        if page == .listens {
            Task { await model.reload() }
        } else {
            cache.removeAll()
            reloadToken += 1
        }
    }

    /// Back/forward history over sidebar pages, like a browser.
    private func recordNavigation(from old: BrowserPage, to new: BrowserPage) {
        guard !navigating else { navigating = false; return }
        guard old != new else { return }
        backStack.append(old)
        forwardStack.removeAll()
    }

    private func goBack() {
        guard let target = backStack.popLast() else { return }
        forwardStack.append(page)
        navigating = true
        page = target
    }

    private func goForward() {
        guard let target = forwardStack.popLast() else { return }
        backStack.append(page)
        navigating = true
        page = target
    }
}
