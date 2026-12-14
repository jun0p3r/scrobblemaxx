import ScrobblemaxxCore
import SwiftUI

/// One feed item, described in a sentence with the track underneath when there is one.
struct FeedEventRow: View {
    let event: FeedEvent

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(Color.accentColor)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(headline).lineLimit(2)
                if let track = event.metadata.trackMetadata {
                    Text("\(track.trackName) — \(track.artistName)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let note = note {
                    Text(note).font(.callout).foregroundStyle(.tertiary).lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            Text(event.date, format: .relative(presentation: .named))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private var symbol: String {
        switch event.eventType {
        case "listen": "headphones"
        case "like": "heart"
        case "follow": "person.badge.plus"
        case "recording_recommendation", "personal_recording_recommendation": "hand.thumbsup"
        case "recording_pin": "pin"
        case "critiquebrainz_review": "text.bubble"
        default: "bell"
        }
    }

    private var headline: String {
        let user = event.userName
        switch event.eventType {
        case "listen": return "\(user) listened to"
        case "like": return "\(user) loved"
        case "follow":
            let follower = event.metadata.userName0 ?? user
            let followed = event.metadata.userName1 ?? "someone"
            return "\(follower) followed \(followed)"
        case "recording_recommendation": return "\(user) recommended"
        case "personal_recording_recommendation": return "\(user) recommended to you"
        case "recording_pin": return "\(user) pinned"
        case "critiquebrainz_review": return "\(user) wrote a review"
        case "notification": return "Notice"
        default: return user
        }
    }

    /// Notification text or a pin's blurb, without HTML.
    private var note: String? {
        guard let raw = event.metadata.message ?? event.metadata.blurbContent else { return nil }
        let text = raw.replacing(#/<[^>]+>/#, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
