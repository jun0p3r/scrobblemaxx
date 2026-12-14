import ScrobblemaxxCore
import SwiftUI

/// Shows the page for a sidebar destination other than Listens.
struct PageRouter: View {
    let page: BrowserPage
    let session: ListenBrainzSession?

    var body: some View {
        if let session {
            switch page {
            case .listens: EmptyView()
            case .stats: StatsPage(session: session)
            case .taste: TastePage(session: session)
            case .playlists: PlaylistsPage(session: session, createdFor: false)
            case .createdForYou: PlaylistsPage(session: session, createdFor: true)
            case .feedActivity: FeedActivityPage(session: session)
            case .following: UserListPage(session: session, followers: false)
            case .followers: UserListPage(session: session, followers: true)
            case .freshReleases: FreshReleasesPage(session: session)
            case .yearInMusic: YearInMusicPage(session: session)
            case .huesound: HuesoundPage(session: session)
            case .linkListens: LinkListensPage(session: session)
            case .similarUsers: SimilarUsersPage(session: session)
            case .musicNeighborhood: MusicNeighborhoodPage(session: session)
            case .coverArtCollage: CoverArtCollagePage(session: session)
            }
        } else {
            ConnectListenBrainzPrompt(page: page)
        }
    }
}
