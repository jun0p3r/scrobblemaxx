import ScrobblemaxxCore
import SwiftUI

/// Recent activity from you and the people you follow.
struct FeedActivityPage: View {
    let session: ListenBrainzSession

    var body: some View {
        AsyncContent(key: "feed.\(session.username)", emptyMessage: "Follow people on ListenBrainz to see what they're listening to.") {
            try await session.client.feedEvents(username: session.username)
        } content: { events in
            List(events, id: \.stableID) { event in
                FeedEventRow(event: event)
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
    }
}
