#if os(iOS)
import MediaPlayer
import ScrobblemaxxCore
import UIKit

/// Plays a song from the user's Apple Music library by title and artist, falling back to an
/// Apple Music search when the library doesn't have it.
@MainActor
enum LibraryPlayer {
    static func play(_ track: Track) {
        if MPMediaLibrary.authorizationStatus() == .authorized, let item = libraryItem(for: track) {
            let player = MPMusicPlayerController.systemMusicPlayer
            player.setQueue(with: MPMediaItemCollection(items: [item]))
            player.play()
        } else {
            openSearch(for: track)
        }
    }

    private static func libraryItem(for track: Track) -> MPMediaItem? {
        let query = MPMediaQuery.songs()
        query.addFilterPredicate(MPMediaPropertyPredicate(
            value: track.title, forProperty: MPMediaItemPropertyTitle, comparisonType: .equalTo))
        query.addFilterPredicate(MPMediaPropertyPredicate(
            value: track.artist, forProperty: MPMediaItemPropertyArtist, comparisonType: .equalTo))
        return query.items?.first
    }

    private static func openSearch(for track: Track) {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "music.apple.com"
        components.path = "/search"
        components.queryItems = [URLQueryItem(name: "term", value: "\(track.title) \(track.artist)")]
        if let url = components.url {
            UIApplication.shared.open(url)
        }
    }
}
#endif
