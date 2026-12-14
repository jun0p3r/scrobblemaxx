import Foundation

/// Keeps what each ListenBrainz page loaded, so a page that SwiftUI rebuilds (after a focus
/// change, or when you come back to it) shows its data at once instead of fetching again.
/// Entries expire after `lifetime`; Reload clears everything.
@MainActor
final class PageDataCache {
    static let lifetime: TimeInterval = 10 * 60

    private var entries: [String: (stored: Date, value: Any?)] = [:]

    /// The value stored under `key` if it is still fresh. `hit` is false when there is nothing
    /// usable, so a stored "no data" result (`value == nil`) still counts as a hit.
    func lookup(_ key: String, now: Date = .now) -> (hit: Bool, value: Any?) {
        guard let entry = entries[key], now.timeIntervalSince(entry.stored) < Self.lifetime else {
            return (false, nil)
        }
        return (true, entry.value)
    }

    func store(_ value: Any?, for key: String) {
        entries[key] = (.now, value)
    }

    func removeAll() {
        entries.removeAll()
    }

    /// Drops every entry whose key starts with `prefix`, after a change makes those pages stale.
    func removeAll(prefix: String) {
        entries = entries.filter { !$0.key.hasPrefix(prefix) }
    }
}
