import AppKit
import ScrobblemaxxCore
import SwiftUI

// MARK: - Window content

/// The Listens browser window: a sidebar of ListenBrainz destinations and a Listens pane that
/// switches between a sortable table ("list") and large artwork rows ("fat").
struct ListensBrowserView: View {
    @EnvironmentObject var engine: ScrobbleEngine
    @StateObject private var model: ListensBrowserModel

    @AppStorage("listensViewMode") private var viewMode: ListensViewMode = .list
    @State private var page: BrowserPage? = .listens
    @State private var backStack: [BrowserPage] = []
    @State private var forwardStack: [BrowserPage] = []
    @State private var navigating = false
    @State private var search = ""
    @State private var filter: ListensFilter = .all
    @State private var addingListen = false

    init(coordinator: ScrobbleCoordinator) {
        _model = StateObject(wrappedValue: ListensBrowserModel(coordinator: coordinator))
    }

    init(model: ListensBrowserModel) {
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        NavigationSplitView {
            BrowserSidebar(selection: $page, sourceName: model.sourceName, listenCount: model.totalCount)
                .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 300)
        } detail: {
            detail
        }
        .navigationTitle(page?.title ?? "Listens")
        .navigationSubtitle(page == .listens ? "\(model.totalCount.formatted()) Songs" : "")
        .toolbar { toolbar }
        .searchable(text: $search, placement: .toolbar)
        .sheet(isPresented: $addingListen) {
            AddListenView { track, date in model.addListen(track, at: date) }
        }
        .task { await model.reload() }
        .onChange(of: page) { [page] newValue in
            recordNavigation(from: page, to: newValue)
        }
        .frame(minWidth: 760, minHeight: 400)
    }

    @ViewBuilder
    private var detail: some View {
        switch page {
        case .listens, nil:
            listensPane
        case .some(let other):
            PlaceholderPane(page: other, profileURL: engine.listenBrainzProfileURL)
        }
    }

    private var visibleEntries: [ListenEntry] {
        ListensQuery.apply(model.entries, search: search, filter: filter)
    }

    @ViewBuilder
    private var listensPane: some View {
        let entries = visibleEntries
        if entries.isEmpty {
            EmptyListensView(
                isLoading: model.isLoading,
                isFiltered: !search.isEmpty || filter != .all,
                errorMessage: model.errorMessage
            )
        } else {
            switch viewMode {
            case .list:
                ListensTable(entries: entries, model: model, onEdit: edit)
            case .fat:
                ListensFatList(entries: entries, model: model, onEdit: edit)
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            Button { go(back: true) } label: { Label("Back", systemImage: "chevron.left") }
                .disabled(backStack.isEmpty)
            Button { go(back: false) } label: { Label("Forward", systemImage: "chevron.right") }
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
            Menu {
                Picker("Show", selection: $filter) {
                    ForEach(ListensFilter.allCases) { f in
                        Label(f.title, systemImage: f.symbol).tag(f)
                    }
                }
                .pickerStyle(.inline)
                Divider()
                Button("Reload from \(model.sourceName)") { Task { await model.reload() } }
                Button("Send Waiting Listens") { Task { await engine.coordinator.flushQueue() } }
                    .disabled(engine.queue.isEmpty)
            } label: {
                Label("Filter", systemImage: filter == .all
                      ? "line.3.horizontal.decrease"
                      : "line.3.horizontal.decrease.circle.fill")
            }
            .help("Filter listens")
        }
        ToolbarItem(placement: .primaryAction) {
            Button { addingListen = true } label: { Label("Add Listen", systemImage: "plus") }
                .help("Add a listen by hand")
                .disabled(engine.coordinator.activeServices.isEmpty)
        }
    }

    private func edit(_ entry: ListenEntry) {
        guard let id = entry.historyID else { return }
        AuxWindow.showEdit(.history(id), engine: engine)
    }

    private func recordNavigation(from old: BrowserPage?, to new: BrowserPage?) {
        guard !navigating else { navigating = false; return }
        guard let old, old != new else { return }
        backStack.append(old)
        forwardStack.removeAll()
    }

    private func go(back: Bool) {
        guard let current = page else { return }
        if back, let target = backStack.popLast() {
            forwardStack.append(current)
            navigating = true
            page = target
        } else if !back, let target = forwardStack.popLast() {
            backStack.append(current)
            navigating = true
            page = target
        }
    }
}

enum ListensViewMode: String {
    case list, fat
}

// MARK: - Sidebar

enum BrowserPage: Hashable {
    case listens, stats, taste, playlists, createdForYou
    case feed(String)
    case explore(String)

    static let feedPages = ["Activity", "Following", "Followers"]
    static let explorePages = [
        "Fresh Releases", "Year in Music", "Huesound", "Link Listens",
        "Similar Users", "Music Neighborhood", "Cover Art Collage",
    ]

    var title: String {
        switch self {
        case .listens: return "Listens"
        case .stats: return "Stats"
        case .taste: return "Taste"
        case .playlists: return "Playlists"
        case .createdForYou: return "Created for You"
        case .feed(let name), .explore(let name): return name
        }
    }

    var symbol: String {
        switch self {
        case .listens: return "headphones"
        case .stats: return "chart.bar.xaxis"
        case .taste: return "heart"
        case .playlists: return "music.note.list"
        case .createdForYou: return "sparkles"
        case .feed: return "dot.radiowaves.left.and.right"
        case .explore: return "safari"
        }
    }
}

private struct BrowserSidebar: View {
    @Binding var selection: BrowserPage?
    let sourceName: String
    let listenCount: Int

    @AppStorage("sidebar.dashboardExpanded") private var dashboardExpanded = true
    @AppStorage("sidebar.feedExpanded") private var feedExpanded = false
    @AppStorage("sidebar.exploreExpanded") private var exploreExpanded = false

    var body: some View {
        List(selection: $selection) {
            Section(sourceName) {
                DisclosureGroup(isExpanded: $dashboardExpanded) {
                    row(.listens).badge(listenCount)
                    row(.stats)
                    row(.taste)
                    row(.playlists)
                    row(.createdForYou)
                } label: {
                    Label("My Dashboard", systemImage: "square.grid.2x2")
                }

                DisclosureGroup(isExpanded: $feedExpanded) {
                    ForEach(BrowserPage.feedPages, id: \.self) { row(.feed($0)) }
                } label: {
                    countedLabel("Feed", symbol: "dot.radiowaves.left.and.right", count: BrowserPage.feedPages.count)
                }

                DisclosureGroup(isExpanded: $exploreExpanded) {
                    ForEach(BrowserPage.explorePages, id: \.self) { row(.explore($0)) }
                } label: {
                    countedLabel("Explore", symbol: "safari", count: BrowserPage.explorePages.count)
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func row(_ page: BrowserPage) -> some View {
        Label(page.title, systemImage: page.symbol).tag(Optional(page))
    }

    private func countedLabel(_ title: String, symbol: String, count: Int) -> some View {
        HStack {
            Label(title, systemImage: symbol)
            Spacer()
            Text("\(count)").foregroundStyle(.secondary).monospacedDigit()
        }
    }
}

// MARK: - List view (table)

private struct ListensTable: View {
    let entries: [ListenEntry]
    @ObservedObject var model: ListensBrowserModel
    let onEdit: (ListenEntry) -> Void

    @State private var selection = Set<ListenEntry.ID>()
    @State private var sortOrder = [KeyPathComparator(\ListenEntry.timestamp, order: .reverse)]

    var body: some View {
        let sorted = entries.sorted(using: sortOrder)
        Table(sorted, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("✓") { entry in
                Toggle("Scrobbled", isOn: .constant(entry.isScrobbled))
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    .help(statusHelp(entry))
            }
            .width(18)

            TableColumn("Name", value: \.title) { entry in
                HStack(spacing: 6) {
                    ArtworkThumb(track: entry.track, size: 16, cornerRadius: 3)
                    Text(entry.title).fontWeight(.medium).lineLimit(1)
                }
                .onAppear { loadMoreIfLast(entry, in: sorted) }
            }
            .width(min: 140, ideal: 180)

            TableColumn("Album", value: \.album) { entry in
                Text(entry.album).foregroundStyle(.secondary).lineLimit(1)
            }
            .width(min: 100, ideal: 150)

            TableColumn("Artist", value: \.artist) { entry in
                Text(entry.artist).foregroundStyle(.secondary).lineLimit(1)
            }
            .width(min: 100, ideal: 150)

            TableColumn("Date Added", value: \.timestamp) { entry in
                Text(ListenDateFormat.short.string(from: entry.date))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .width(min: 120, ideal: 140)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: true))
        .contextMenu(forSelectionType: ListenEntry.ID.self) { ids in
            if let entry = sorted.first(where: { ids.contains($0.id) }), ids.count == 1 {
                ListenActions(entry: entry, model: model, onEdit: onEdit)
            }
        } primaryAction: { ids in
            if let entry = sorted.first(where: { ids.contains($0.id) }) { onEdit(entry) }
        }
    }

    private func loadMoreIfLast(_ entry: ListenEntry, in sorted: [ListenEntry]) {
        guard entry.id == sorted.last?.id else { return }
        Task { await model.loadMore() }
    }

    private func statusHelp(_ entry: ListenEntry) -> String {
        switch entry.source {
        case .remote: return "On \(model.sourceName)"
        case .local(.sent): return "Scrobbled"
        case .local(.resent): return "Correction sent"
        case .local(.queued): return "Waiting to send"
        case .local(.ignored): return "Ignored by service"
        case .local(.rejected): return "Rejected by service"
        }
    }
}

// MARK: - Fat view (artwork rows)

private struct ListensFatList: View {
    let entries: [ListenEntry]
    @ObservedObject var model: ListensBrowserModel
    let onEdit: (ListenEntry) -> Void

    @State private var selection: ListenEntry.ID?

    var body: some View {
        List(selection: $selection) {
            ForEach(entries) { entry in
                FatListenRow(entry: entry, model: model, selected: selection == entry.id, onEdit: onEdit)
                    .tag(entry.id)
                    .contextMenu { ListenActions(entry: entry, model: model, onEdit: onEdit) }
                    .onAppear {
                        if entry.id == entries.last?.id { Task { await model.loadMore() } }
                    }
            }
            if model.isLoading {
                HStack { Spacer(); ProgressView().controlSize(.small); Spacer() }
            }
        }
        .listStyle(.inset)
    }
}

private struct FatListenRow: View {
    let entry: ListenEntry
    @ObservedObject var model: ListensBrowserModel
    let selected: Bool
    let onEdit: (ListenEntry) -> Void
    @State private var hovering = false

    private var showActions: Bool { hovering || selected }

    var body: some View {
        HStack(spacing: 12) {
            ArtworkThumb(track: entry.track, size: 44, cornerRadius: 4)

            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title).font(.body.weight(.semibold)).lineLimit(1)
                Text(entry.album.isEmpty ? " " : entry.album).foregroundStyle(.secondary).lineLimit(1)
                Text(entry.artist).foregroundStyle(.secondary).lineLimit(1)
            }
            .font(.callout)

            Spacer(minLength: 12)

            if showActions {
                HStack(spacing: 18) {
                    feedbackButton(.love, on: "heart.fill", off: "heart", help: "Love")
                    feedbackButton(.hate, on: "heart.slash.fill", off: "heart.slash", help: "Hate")
                    Menu {
                        ListenActions(entry: entry, model: model, onEdit: onEdit)
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("More")
                }
                .foregroundStyle(selected ? Color.white : Color.accentColor)
                .padding(.trailing, 24)
            } else if entry.feedback != .none {
                Image(systemName: entry.feedback == .love ? "heart.fill" : "heart.slash.fill")
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 24)
            }

            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 4) {
                    if entry.isPending {
                        Image(systemName: "clock").help("Waiting to send")
                    } else if entry.isFailed {
                        Image(systemName: "exclamationmark.triangle.fill").help("Not accepted by the service")
                    }
                    Text(ListenDateFormat.relative.string(from: entry.date))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                Text(entry.track.duration > 0 ? ListenDateFormat.duration(entry.track.duration) : "")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 4)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.primary.opacity(hovering && !selected ? 0.06 : 0))
                .padding(.horizontal, -6)
        )
        .onHover { hovering = $0 }
    }

    private func feedbackButton(_ value: ListenFeedback, on: String, off: String, help: String) -> some View {
        Button {
            Task { await model.toggleFeedback(value, for: entry) }
        } label: {
            Image(systemName: entry.feedback == value ? on : off)
        }
        .buttonStyle(.plain)
        .disabled(entry.recordingMSID == nil)
        .help(entry.recordingMSID == nil ? "Available once \(model.sourceName) has this listen" : help)
        .accessibilityLabel(help)
    }
}

/// Shared row actions for the ellipsis menu and context menus.
private struct ListenActions: View {
    let entry: ListenEntry
    @ObservedObject var model: ListensBrowserModel
    let onEdit: (ListenEntry) -> Void

    var body: some View {
        if entry.recordingMSID != nil {
            Button(entry.feedback == .love ? "Remove Love" : "Love") {
                Task { await model.toggleFeedback(.love, for: entry) }
            }
            Button(entry.feedback == .hate ? "Remove Hate" : "Hate") {
                Task { await model.toggleFeedback(.hate, for: entry) }
            }
            Divider()
        }
        if entry.historyID != nil {
            Button("Edit Scrobble…") { onEdit(entry) }
        }
        Button("Copy Title and Artist") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString("\(entry.title) — \(entry.artist)", forType: .string)
        }
        Button("Search in Apple Music") {
            let term = "\(entry.title) \(entry.artist)"
                .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            if let url = URL(string: "music://music.apple.com/search?term=\(term)") {
                NSWorkspace.shared.open(url)
            }
        }
    }
}

// MARK: - Supporting views

/// Album art from the shared cache, fetched on demand, with the design's gray placeholder.
struct ArtworkThumb: View {
    @EnvironmentObject var engine: ScrobbleEngine
    let track: Track
    let size: CGFloat
    let cornerRadius: CGFloat
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                Color.secondary.opacity(0.15)
                Image(systemName: "photo")
                    .font(.system(size: size * 0.45))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(.primary.opacity(0.08)))
        .task(id: ArtworkProvider.key(for: track)) {
            if let cached = ArtworkProvider.shared.cached(for: track) {
                image = cached
                return
            }
            // Brief delay so fast scrolling doesn't fire a lookup for every row it passes.
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            image = await ArtworkProvider.shared.fetch(for: track, musicData: nil, client: engine.client)
        }
    }
}

private struct EmptyListensView: View {
    let isLoading: Bool
    let isFiltered: Bool
    let errorMessage: String?

    var body: some View {
        VStack(spacing: 8) {
            if isLoading {
                ProgressView()
            } else {
                Image(systemName: isFiltered ? "magnifyingglass" : "music.note.list")
                    .font(.system(size: 32))
                    .foregroundStyle(.tertiary)
                Text(isFiltered ? "No Matching Listens" : "No Listens Yet")
                    .font(.headline)
                Text(errorMessage ?? (isFiltered
                    ? "Try a different search or filter."
                    : "Songs you play in Apple Music will show up here once they're scrobbled."))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct PlaceholderPane: View {
    let page: BrowserPage
    let profileURL: URL?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: page.symbol)
                .font(.system(size: 32))
                .foregroundStyle(.tertiary)
            Text(page.title).font(.headline)
            Text("This page isn't built yet.").foregroundStyle(.secondary)
            if let profileURL {
                Button("Open ListenBrainz Profile") { NSWorkspace.shared.open(profileURL) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Sheet for adding a listen by hand.
struct AddListenView: View {
    let onAdd: (Track, Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var artist = ""
    @State private var album = ""
    @State private var date = Date()

    private var canAdd: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && !artist.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add Listen").font(.headline)
            Form {
                TextField("Title", text: $title)
                TextField("Artist", text: $artist)
                TextField("Album", text: $album, prompt: Text("Optional"))
                DatePicker("Listened", selection: $date, in: ...Date())
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Add Listen") {
                    let trimmedAlbum = album.trimmingCharacters(in: .whitespaces)
                    onAdd(Track(
                        artist: artist.trimmingCharacters(in: .whitespaces),
                        title: title.trimmingCharacters(in: .whitespaces),
                        album: trimmedAlbum.isEmpty ? nil : trimmedAlbum,
                        duration: 0
                    ), date)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canAdd)
            }
        }
        .padding(20)
        .frame(width: 360)
    }
}

enum ListenDateFormat {
    /// "12/14/26, 10:27 AM"
    static let short: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()

    /// "Yesterday at 10:03 PM"
    static let relative: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        f.doesRelativeDateFormatting = true
        return f
    }()

    /// "3:39"
    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

#if DEBUG
@MainActor
private func previewBrowser(mode: ListensViewMode) -> some View {
    UserDefaults.standard.set(mode.rawValue, forKey: "listensViewMode")
    let engine = ScrobbleEngine()
    let model = ListensBrowserModel(coordinator: engine.coordinator)
    model.showSample(ListensBrowserModel.sampleListens, serverCount: 2_344, feedback: ["sample-0": .love])
    return ListensBrowserView(model: model)
        .environmentObject(engine)
        .frame(width: 900, height: 480)
}

#Preview("List") { previewBrowser(mode: .list) }
#Preview("Artwork") { previewBrowser(mode: .fat) }
#endif
