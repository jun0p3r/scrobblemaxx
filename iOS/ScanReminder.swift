#if os(iOS)
import Foundation
import UserNotifications

/// A local notification reminding people to open the app and scan when they haven't for a few
/// days, since iOS only scans in the background now and then. Each scan pushes it back.
@MainActor
enum ScanReminder {
    static let interval: TimeInterval = 3 * 24 * 60 * 60
    private static let identifier = "scan-reminder"

    /// Asks for permission to notify. Returns whether reminders can be shown.
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Replaces any pending reminder with one due `interval` after `lastScan`.
    static func schedule(after lastScan: Date) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        let fireDate = max(lastScan.addingTimeInterval(interval), .now.addingTimeInterval(60))
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Time to Scrobble")
        content.body = String(localized: "Open Scrobblemaxx to scan your library and scrobble recent plays.")
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: fireDate.timeIntervalSinceNow, repeats: false)
        center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
#endif
