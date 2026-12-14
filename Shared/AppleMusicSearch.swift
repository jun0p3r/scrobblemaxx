import Foundation

/// Links that open a search in Apple Music, used by listen rows and stats rows on both platforms.
enum AppleMusicSearch {
    /// A search for `term` in the Music app. The Mac uses the `music:` scheme so the app opens
    /// directly; iOS uses the web link, which the Music app claims as a universal link.
    static func url(for term: String) -> URL? {
        var components = URLComponents()
        #if os(macOS)
        components.scheme = "music"
        #else
        components.scheme = "https"
        #endif
        components.host = "music.apple.com"
        components.path = "/search"
        components.queryItems = [URLQueryItem(name: "term", value: term)]
        return components.url
    }
}
