import ScrobblemaxxCore
import SwiftUI

/// Users whose listening resembles yours, most similar first.
struct SimilarUsersPage: View {
    let session: ListenBrainzSession

    var body: some View {
        AsyncContent(key: "similarUsers.\(session.username)", emptyMessage: "ListenBrainz needs more listens before it can find similar users.") {
            try await session.client.similarUsers(username: session.username)
        } content: { users in
            List(users.sorted { $0.similarity > $1.similarity }) { user in
                UserRow(name: user.userName, url: session.profileURL(for: user.userName), similarity: user.similarity)
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
    }
}
