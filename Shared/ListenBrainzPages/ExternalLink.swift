import Foundation

/// A web page about an artist, album, or recording, offered from a stats row's menu.
struct ExternalLink {
    let title: String
    let url: URL

    /// The artist's page on ListenBrainz.
    static func artist(_ mbid: String?) -> ExternalLink? {
        page("Open Artist on ListenBrainz", "https://listenbrainz.org/artist/", mbid)
    }

    /// The album's page on ListenBrainz.
    static func album(_ releaseGroupMBID: String?) -> ExternalLink? {
        page("Open Album on ListenBrainz", "https://listenbrainz.org/album/", releaseGroupMBID)
    }

    /// ListenBrainz has no page per recording, so tracks link to MusicBrainz.
    static func recording(_ mbid: String?) -> ExternalLink? {
        page("Open Track on MusicBrainz", "https://musicbrainz.org/recording/", mbid)
    }

    private static func page(_ title: String, _ base: String, _ mbid: String?) -> ExternalLink? {
        guard let mbid, !mbid.isEmpty, let url = URL(string: base + mbid) else { return nil }
        return ExternalLink(title: title, url: url)
    }
}
