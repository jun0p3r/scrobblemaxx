import Foundation
import Security

/// Everything secret lives in a single Keychain item so a rebuilt (re-signed) app
/// triggers at most one access prompt.
struct Credentials: Codable, Equatable {
    // Last.fm
    var apiKey = ""
    var apiSecret = ""
    var sessionKey: String?
    var username: String?

    // ListenBrainz (or compatible self-hosted server such as Maloja / Koito)
    var listenBrainzToken = ""
    var listenBrainzUsername: String?
    var listenBrainzURL = ""

    var hasAPIKeys: Bool { !apiKey.isEmpty && !apiSecret.isEmpty }
    var isLastfmLoggedIn: Bool { hasAPIKeys && sessionKey != nil }
    var isListenBrainzLoggedIn: Bool { !listenBrainzToken.isEmpty && listenBrainzUsername != nil }
    var isLoggedIn: Bool { isLastfmLoggedIn || isListenBrainzLoggedIn }

    init(
        apiKey: String = "",
        apiSecret: String = "",
        sessionKey: String? = nil,
        username: String? = nil,
        listenBrainzToken: String = "",
        listenBrainzUsername: String? = nil,
        listenBrainzURL: String = ""
    ) {
        self.apiKey = apiKey
        self.apiSecret = apiSecret
        self.sessionKey = sessionKey
        self.username = username
        self.listenBrainzToken = listenBrainzToken
        self.listenBrainzUsername = listenBrainzUsername
        self.listenBrainzURL = listenBrainzURL
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        apiKey = try c.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        apiSecret = try c.decodeIfPresent(String.self, forKey: .apiSecret) ?? ""
        sessionKey = try c.decodeIfPresent(String.self, forKey: .sessionKey)
        username = try c.decodeIfPresent(String.self, forKey: .username)
        listenBrainzToken = try c.decodeIfPresent(String.self, forKey: .listenBrainzToken) ?? ""
        listenBrainzUsername = try c.decodeIfPresent(String.self, forKey: .listenBrainzUsername)
        listenBrainzURL = try c.decodeIfPresent(String.self, forKey: .listenBrainzURL) ?? ""
    }
}

enum Keychain {
    private static let service = "com.fr.LastfmScrobbler"
    private static let account = "credentials"

    private static var baseQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    static func load() -> Credentials {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let creds = try? JSONDecoder().decode(Credentials.self, from: data)
        else { return Credentials() }
        return creds
    }

    static func save(_ creds: Credentials) {
        guard let data = try? JSONEncoder().encode(creds) else { return }
        let update = [kSecValueData as String: data]
        let status = SecItemUpdate(baseQuery as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var add = baseQuery
            add[kSecValueData as String] = data
            SecItemAdd(add as CFDictionary, nil)
        }
    }
}
