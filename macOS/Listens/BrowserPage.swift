/// A destination in the Listens browser sidebar.
enum BrowserPage: Hashable {
    case listens, stats, taste, playlists, createdForYou
    case feed(String)
    case explore(String)

    static let dashboardPages: [BrowserPage] = [.listens, .stats, .taste, .playlists, .createdForYou]
    static let feedPages = ["Activity", "Following", "Followers"]
    static let explorePages = [
        "Fresh Releases", "Year in Music", "Huesound", "Link Listens",
        "Similar Users", "Music Neighborhood", "Cover Art Collage",
    ]

    var title: String {
        switch self {
        case .listens: "Listens"
        case .stats: "Stats"
        case .taste: "Taste"
        case .playlists: "Playlists"
        case .createdForYou: "Created for You"
        case .feed(let name), .explore(let name): name
        }
    }

    var symbol: String {
        switch self {
        case .listens: "headphones"
        case .stats: "chart.bar.xaxis"
        case .taste: "heart"
        case .playlists: "music.note.list"
        case .createdForYou: "sparkles"
        case .feed: "dot.radiowaves.left.and.right"
        case .explore: "safari"
        }
    }
}
