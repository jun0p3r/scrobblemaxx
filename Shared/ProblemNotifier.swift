import ScrobblemaxxCore
import UserNotifications

/// Posts a notification for each `ScrobbleProblem`. Permission is requested as "provisional",
/// so the first notifications arrive quietly in Notification Center without a prompt; people
/// can promote or turn them off in System Settings.
@MainActor
enum ProblemNotifier {
    private static var requestedAuthorization = false

    static func post(_ problem: ScrobbleProblem) {
        let content = UNMutableNotificationContent()
        content.title = problem.title
        content.body = problem.body
        content.threadIdentifier = "scrobble-problems"
        let request = UNNotificationRequest(identifier: problem.identifier, content: content, trigger: nil)

        Task {
            let center = UNUserNotificationCenter.current()
            if !requestedAuthorization {
                requestedAuthorization = true
                _ = try? await center.requestAuthorization(options: [.alert, .sound, .provisional])
            }
            try? await center.add(request)
        }
    }
}
