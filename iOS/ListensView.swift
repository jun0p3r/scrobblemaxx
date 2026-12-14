#if os(iOS)
import MediaPlayer
import ScrobblemaxxCore
import SwiftUI

/// iPhone/iPad take on the macOS Listens browser: artwork rows (or compact rows), search,
/// filters, love/hate, and adding a listen by hand.
struct ListensView: View {
    @EnvironmentObject var scanner: IOSLibraryScanner
    @StateObject private var model: ListensBrowserModel

    @AppStorage("listensViewMode") private var viewMode: ListensLayout = .artwork
    @State private var search = ""
    @State private var filter: ListensFilter = .all
    @State private var addingListen = false
    @State private var editingItem: HistoryItem?

    init(coordinator: ScrobbleCoordinator) {
        _model = StateObject(wrappedValue: ListensBrowserModel(coordinator: coordinator))
    }

    init(model: ListensBrowserModel) {
        _model = StateObject(wrappedValue: model)
    }

    private var entries: [ListenEntry] {
        ListensQuery.apply(model.entries, search: search, filter: filter)
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Listens")
                .navigationSubtitle("\(model.totalCount.formatted()) Songs · \(model.sourceName)")
                .searchable(text: $search, prompt: "Title, artist, or album")
                .toolbar { toolbar }
                .refreshable { await model.reload() }
                .sheet(isPresented: $addingListen) {
                    AddListenSheet { track, date in model.addListen(track, at: date) }
                }
                .sheet(item: $editingItem) { item in
                    EditScrobbleSheet(mode: .historyItem(item))
                }
        }
        .task { await model.reload() }
    }

    @ViewBuilder
    private var content: some View {
        let entries = entries
        if entries.isEmpty {
            if model.isLoading {
                ProgressView()
            } else if !search.isEmpty || filter != .all {
                ContentUnavailableView.search(text: search)
            } else {
                ContentUnavailableView(
                    "No Listens Yet",
                    systemImage: "music.note.list",
                    description: Text(model.errorMessage ?? "Songs you scrobble will show up here.")
                )
            }
        } else {
            List {
                ForEach(entries) { entry in
                    row(entry)
                        .onAppear {
                            if entry.id == entries.last?.id { Task { await model.loadMore() } }
                        }
                }
                if model.isLoading {
                    HStack { Spacer(); ProgressView(); Spacer() }
                        .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
        }
    }

    private func row(_ entry: ListenEntry) -> some View {
        Button {
            edit(entry)
        } label: {
            switch viewMode {
            case .artwork: ArtworkListenRow(entry: entry)
            case .compact: CompactListenRow(entry: entry)
            }
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            if entry.recordingMSID != nil {
                Button {
                    Task { await model.toggleFeedback(.love, for: entry) }
                } label: {
                    Label(entry.feedback == .love ? "Unlove" : "Love",
                          systemImage: entry.feedback == .love ? "heart.slash" : "heart.fill")
                }
                .tint(.pink)
            }
        }
        .swipeActions(edge: .trailing) {
            if entry.recordingMSID != nil {
                Button {
                    Task { await model.toggleFeedback(.hate, for: entry) }
                } label: {
                    Label(entry.feedback == .hate ? "Clear" : "Hate", systemImage: "heart.slash.fill")
                }
                .tint(.gray)
            }
        }
        .contextMenu {
            if entry.recordingMSID != nil {
                Button {
                    Task { await model.toggleFeedback(.love, for: entry) }
                } label: {
                    Label(entry.feedback == .love ? "Remove Love" : "Love", systemImage: "heart")
                }
                Button {
                    Task { await model.toggleFeedback(.hate, for: entry) }
                } label: {
                    Label(entry.feedback == .hate ? "Remove Hate" : "Hate", systemImage: "heart.slash")
                }
            }
            if entry.historyID != nil {
                Button { edit(entry) } label: { Label("Edit Scrobble", systemImage: "pencil") }
            }
            Button {
                UIPasteboard.general.string = "\(entry.title) — \(entry.artist)"
            } label: {
                Label("Copy Title and Artist", systemImage: "doc.on.doc")
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Layout", selection: $viewMode) {
                    Label("Artwork", systemImage: "rectangle.grid.1x2").tag(ListensLayout.artwork)
                    Label("Compact", systemImage: "list.bullet").tag(ListensLayout.compact)
                }
                Picker("Show", selection: $filter) {
                    ForEach(ListensFilter.allCases) { f in
                        Label(f.title, systemImage: f.symbol).tag(f)
                    }
                }
                .pickerStyle(.menu)
            } label: {
                Label("View Options", systemImage: filter == .all
                      ? "line.3.horizontal.decrease"
                      : "line.3.horizontal.decrease.circle.fill")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { addingListen = true } label: { Label("Add Listen", systemImage: "plus") }
                .disabled(model.coordinator.activeServices.isEmpty)
        }
    }

    private func edit(_ entry: ListenEntry) {
        guard let id = entry.historyID,
              let item = model.coordinator.history.first(where: { $0.id == id })
        else { return }
        editingItem = item
    }
}

enum ListensLayout: String {
    case artwork, compact
}

// MARK: - Rows

private struct ArtworkListenRow: View {
    let entry: ListenEntry

    var body: some View {
        HStack(spacing: 12) {
            LibraryArtwork(track: entry.track, size: 56)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.body.weight(.semibold)).lineLimit(1)
                if !entry.album.isEmpty {
                    Text(entry.album).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Text(entry.artist).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 6) {
                Text(entry.date.formatted(.relative(presentation: .named, unitsStyle: .abbreviated)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    StatusGlyph(entry: entry)
                    if entry.track.duration > 0 {
                        Text(Duration.seconds(entry.track.duration).formatted(.time(pattern: .minuteSecond)))
                            .monospacedDigit()
                    }
                }
                .font(.caption)
                .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

private struct CompactListenRow: View {
    let entry: ListenEntry

    var body: some View {
        HStack(spacing: 10) {
            LibraryArtwork(track: entry.track, size: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title).font(.subheadline.weight(.medium)).lineLimit(1)
                Text([entry.artist, entry.album].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            StatusGlyph(entry: entry).font(.caption)
            Text(entry.date.formatted(date: .numeric, time: .shortened))
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .contentShape(Rectangle())
    }
}

/// Love/hate and delivery state, kept small so rows stay calm.
private struct StatusGlyph: View {
    let entry: ListenEntry

    var body: some View {
        if entry.feedback == .love {
            Image(systemName: "heart.fill").foregroundStyle(.pink).accessibilityLabel("Loved")
        } else if entry.feedback == .hate {
            Image(systemName: "heart.slash.fill").accessibilityLabel("Hated")
        } else if entry.isPending {
            Image(systemName: "clock").accessibilityLabel("Waiting to send")
        } else if entry.isFailed {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).accessibilityLabel("Rejected")
        }
    }
}

/// Artwork from the user's Apple Music library, matched by title and artist.
private struct LibraryArtwork: View {
    let track: Track
    let size: CGFloat
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                Color.secondary.opacity(0.15)
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.12, style: .continuous))
        .task(id: "\(track.artist)|\(track.title)") {
            image = await LibraryArtworkCache.shared.image(for: track, side: size * 2)
        }
    }
}

@MainActor
private final class LibraryArtworkCache {
    static let shared = LibraryArtworkCache()
    private var images: [String: UIImage] = [:]
    private var misses = Set<String>()

    func image(for track: Track, side: CGFloat) async -> UIImage? {
        let key = "\(track.artist.lowercased())|\(track.title.lowercased())"
        if let cached = images[key] { return cached }
        guard !misses.contains(key), MPMediaLibrary.authorizationStatus() == .authorized else { return nil }
        let title = track.title
        let artist = track.artist
        let found = await Task.detached(priority: .utility) { () -> UIImage? in
            let query = MPMediaQuery.songs()
            query.addFilterPredicate(MPMediaPropertyPredicate(value: title, forProperty: MPMediaItemPropertyTitle))
            query.addFilterPredicate(MPMediaPropertyPredicate(value: artist, forProperty: MPMediaItemPropertyArtist))
            return query.items?.first?.artwork?.image(at: CGSize(width: side, height: side))
        }.value
        if let found { images[key] = found } else { misses.insert(key) }
        return found
    }
}

// MARK: - Add listen

private struct AddListenSheet: View {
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
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $title)
                    TextField("Artist", text: $artist)
                    TextField("Album (optional)", text: $album)
                }
                Section {
                    DatePicker("Listened", selection: $date, in: ...Date())
                }
            }
            .navigationTitle("Add Listen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let trimmedAlbum = album.trimmingCharacters(in: .whitespaces)
                        onAdd(Track(
                            artist: artist.trimmingCharacters(in: .whitespaces),
                            title: title.trimmingCharacters(in: .whitespaces),
                            album: trimmedAlbum.isEmpty ? nil : trimmedAlbum,
                            duration: 0
                        ), date)
                        dismiss()
                    }
                    .disabled(!canAdd)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

#if DEBUG
#Preview {
    let scanner = IOSLibraryScanner()
    let model = ListensBrowserModel(coordinator: scanner.coordinator)
    model.showSample(ListensBrowserModel.sampleListens, serverCount: 2_344, feedback: ["sample-0": .love])
    return ListensView(model: model).environmentObject(scanner)
}
#endif
#endif
