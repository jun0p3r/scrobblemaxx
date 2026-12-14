import Foundation

/// Something about sending scrobbles that the user should hear about even when the app isn't
/// open in front of them. `ScrobbleCoordinator.onProblem` reports these; the apps turn them
/// into notifications.
public enum ScrobbleProblem: Equatable, Sendable {
    /// A service refused scrobbles for good (they won't be retried).
    case rejected(service: ScrobbleService, count: Int, message: String)
    /// Sending keeps failing with a temporary error; scrobbles stay queued.
    case keepsFailing(service: ScrobbleService, message: String)
    /// The service no longer accepts the saved login.
    case needsSignIn(service: ScrobbleService)

    public var service: ScrobbleService {
        switch self {
        case .rejected(let service, _, _), .keepsFailing(let service, _), .needsSignIn(let service): service
        }
    }

    public var title: String {
        switch self {
        case .rejected(let service, let count, _):
            count == 1 ? "\(service.displayName) rejected a scrobble" : "\(service.displayName) rejected \(count) scrobbles"
        case .keepsFailing(let service, _):
            "Scrobbles aren't reaching \(service.displayName)"
        case .needsSignIn(let service):
            "Sign in to \(service.displayName) again"
        }
    }

    public var body: String {
        switch self {
        case .rejected(_, _, let message):
            message
        case .keepsFailing(_, let message):
            "They're saved and will be sent once it works again. \(message)"
        case .needsSignIn:
            "Scrobbles are saved until you sign in again in Settings."
        }
    }

    /// Notifications with the same identifier replace each other, so a problem that keeps
    /// happening shows once per service and kind.
    public var identifier: String {
        switch self {
        case .rejected(let service, _, _): "rejected.\(service.rawValue)"
        case .keepsFailing(let service, _): "failing.\(service.rawValue)"
        case .needsSignIn(let service): "signin.\(service.rawValue)"
        }
    }
}
