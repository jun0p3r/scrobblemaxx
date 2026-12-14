/// A destination in the Listens browser sidebar, grouped like the ListenBrainz website.
enum BrowserPage: String, Hashable, CaseIterable {
    case listens, stats, taste, playlists, createdForYou
    case feedActivity, following, followers
    case freshReleases, yearInMusic, huesound, linkListens, similarUsers, musicNeighborhood, coverArtCollage

    static let dashboardPages: [BrowserPage] = [.listens, .stats, .taste, .playlists, .createdForYou]
    static let feedPages: [BrowserPage] = [.feedActivity, .following, .followers]
    static let explorePages: [BrowserPage] = [
        .freshReleases, .yearInMusic, .huesound, .linkListens, .similarUsers, .musicNeighborhood, .coverArtCollage,
    ]

    var title: String {
        switch self {
        case .listens: "Listens"
        case .stats: "Stats"
        case .taste: "Taste"
        case .playlists: "Playlists"
        case .createdForYou: "Created for You"
        case .feedActivity: "Activity"
        case .following: "Following"
        case .followers: "Followers"
        case .freshReleases: "Fresh Releases"
        case .yearInMusic: "Year in Music"
        case .huesound: "Huesound"
        case .linkListens: "Link Listens"
        case .similarUsers: "Similar Users"
        case .musicNeighborhood: "Music Neighborhood"
        case .coverArtCollage: "Cover Art Collage"
        }
    }

    var symbol: String {
        switch self {
        case .listens: "headphones"
        case .stats: "chart.bar.xaxis"
        case .taste: "heart"
        case .playlists: "music.note.list"
        case .createdForYou: "sparkles"
        case .feedActivity: "bell"
        case .following: "person.2"
        case .followers: "person.3"
        case .freshReleases: "calendar.badge.plus"
        case .yearInMusic: "calendar"
        case .huesound: "paintpalette"
        case .linkListens: "link"
        case .similarUsers: "person.2.wave.2"
        case .musicNeighborhood: "circle.hexagongrid"
        case .coverArtCollage: "square.grid.3x3"
        }
    }
}
