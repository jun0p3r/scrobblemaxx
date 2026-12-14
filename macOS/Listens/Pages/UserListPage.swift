import ScrobblemaxxCore
import SwiftUI

/// People you follow, or who follow you. Selecting one opens their profile.
struct UserListPage: View {
    let session: ListenBrainzSession
    let followers: Bool

    var body: some View {
        AsyncContent(
            key: followers ? "followers" : "following",
            emptyMessage: followers ? "Nobody follows you yet." : "You don't follow anyone yet."
        ) {
            followers
                ? try await session.client.followers(username: session.username)
                : try await session.client.following(username: session.username)
        } content: { names in
            List(names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }, id: \.self) { name in
                UserRow(name: name, url: session.profileURL(for: name))
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
    }
}
