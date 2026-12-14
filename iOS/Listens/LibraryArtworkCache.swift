#if os(iOS)
import MediaPlayer
import ScrobblemaxxCore
import UIKit

/// In-memory cache of library artwork, remembering misses so each song is queried once.
@MainActor
final class LibraryArtworkCache {
    static let shared = LibraryArtworkCache()
    private let images: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 300
        return cache
    }()
    private var misses = Set<String>()

    func image(for track: Track, side: Double) async -> UIImage? {
        let key = "\(track.artist.lowercased())|\(track.title.lowercased())"
        if let cached = images.object(forKey: key as NSString) { return cached }
        guard !misses.contains(key), MPMediaLibrary.authorizationStatus() == .authorized else { return nil }
        let found = await Self.queryLibrary(title: track.title, artist: track.artist, side: side)
        if let found {
            images.setObject(found, forKey: key as NSString)
        } else {
            misses.insert(key)
        }
        return found
    }

    /// `MPMediaQuery` is synchronous and can be slow, so it runs off the main actor.
    nonisolated private static func queryLibrary(title: String, artist: String, side: Double) async -> UIImage? {
        let query = MPMediaQuery.songs()
        query.addFilterPredicate(MPMediaPropertyPredicate(value: title, forProperty: MPMediaItemPropertyTitle))
        query.addFilterPredicate(MPMediaPropertyPredicate(value: artist, forProperty: MPMediaItemPropertyArtist))
        return query.items?.first?.artwork?.image(at: CGSize(width: side, height: side))
    }
}
#endif
