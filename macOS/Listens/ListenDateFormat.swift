import Foundation

/// Text formats for listen rows.
enum ListenDateFormat {
    /// "Yesterday at 10:03 PM". No `FormatStyle` produces this wording, so it needs a `DateFormatter`.
    static let relative: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()

    /// "3:39"
    static func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded()).formatted(.time(pattern: .minuteSecond))
    }
}
