import Foundation
import Network

/// Watches whether the device has a usable network connection and reports changes on the
/// main actor. Used to show "Offline" next to waiting scrobbles and to send them as soon as
/// the connection returns.
@MainActor
public final class NetworkMonitor {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.fr.LastfmScrobbler.NetworkMonitor")

    /// Starts watching. `onChange` receives `true` when online, `false` when offline, and is
    /// called once soon after starting with the current state.
    public init(onChange: @escaping @MainActor (Bool) -> Void) {
        monitor.pathUpdateHandler = { path in
            let online = path.status == .satisfied
            Task { @MainActor in onChange(online) }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
