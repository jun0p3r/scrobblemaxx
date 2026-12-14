import Foundation

/// A signed-in ListenBrainz account: the client plus the username the token belongs to.
public struct ListenBrainzSession: Sendable {
    public let client: ListenBrainzClient
    public let username: String

    public init(client: ListenBrainzClient, username: String) {
        self.client = client
        self.username = username
    }

    /// Profile page for any user on the same server.
    public func profileURL(for user: String) -> URL? {
        client.profileURL(username: user)
    }
}

extension ScrobbleCoordinator {
    /// The current ListenBrainz account, or `nil` when ListenBrainz isn't connected.
    public var listenBrainzSession: ListenBrainzSession? {
        guard let client = listenBrainzClient, let username = credentials.listenBrainzUsername else { return nil }
        return ListenBrainzSession(client: client, username: username)
    }

    /// Changes whenever the connected ListenBrainz account or server changes. Views use it to
    /// throw away pages cached for the previous account.
    public var listenBrainzAccountID: String {
        "\(credentials.listenBrainzURL)|\(credentials.listenBrainzUsername ?? "")|\(credentials.isListenBrainzLoggedIn)"
    }
}
