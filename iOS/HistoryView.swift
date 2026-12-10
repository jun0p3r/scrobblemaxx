#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var scanner: IOSLibraryScanner
    @State private var editingItem: HistoryItem?

    private var coordinator: ScrobbleCoordinator { scanner.coordinator }

    var body: some View {
        NavigationStack {
            Group {
                if coordinator.history.isEmpty {
                    emptyState
                } else {
                    List {
                        if !coordinator.queue.isEmpty {
                            Section {
                                HStack {
                                    Label(
                                        "\(coordinator.queue.count) waiting to send",
                                        systemImage: "clock.arrow.circlepath"
                                    )
                                    .foregroundStyle(.secondary)
                                    Spacer()
                                    Button("Retry") {
                                        Task { await coordinator.flushQueue() }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                        }

                        if !coordinator.status.isEmpty {
                            Section {
                                Label(coordinator.status, systemImage: "exclamationmark.circle")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Section("Recent Scrobbles") {
                            ForEach(coordinator.history) { item in
                                Button {
                                    editingItem = item
                                } label: {
                                    HistoryRow(item: item)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .refreshable {
                        await coordinator.flushQueue()
                    }
                }
            }
            .navigationTitle("History")
            .sheet(item: $editingItem) { item in
                EditScrobbleSheet(mode: .historyItem(item))
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if #available(iOS 17, *) {
            ContentUnavailableView(
                "No Scrobbles Yet",
                systemImage: "music.note.list",
                description: Text("Plays you scrobble from the Scan tab will appear here.")
            )
        } else {
            VStack(spacing: 10) {
                Image(systemName: "music.note.list")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text("No Scrobbles Yet")
                    .font(.headline)
                Text("Plays you scrobble from the Scan tab will appear here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
    }
}

private struct HistoryRow: View {
    let item: HistoryItem

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.scrobble.track.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text(item.scrobble.track.artist)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(item.date, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            Image(systemName: statusIcon)
                .foregroundStyle(statusColor)
                .accessibilityLabel(statusLabel)
        }
        .contentShape(Rectangle())
    }

    private var statusIcon: String {
        switch item.status {
        case .queued: return "clock"
        case .sent: return "checkmark.circle.fill"
        case .resent: return "arrow.triangle.2.circlepath"
        case .ignored: return "exclamationmark.triangle.fill"
        case .rejected: return "xmark.octagon.fill"
        }
    }

    private var statusColor: Color {
        switch item.status {
        case .queued: return .secondary
        case .sent, .resent: return .green
        case .ignored: return .orange
        case .rejected: return .red
        }
    }

    private var statusLabel: String {
        switch item.status {
        case .queued: return "Waiting to send"
        case .sent: return "Scrobbled"
        case .resent: return "Correction sent"
        case .ignored: return "Ignored by service"
        case .rejected: return "Rejected by service"
        }
    }
}
#endif
