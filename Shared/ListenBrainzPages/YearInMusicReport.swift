import ScrobblemaxxCore
import SwiftUI

/// The body of a Year in Music report.
struct YearInMusicReport: View {
    let report: YearInMusic

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .top)], spacing: 12) {
                if let listens = report.totalListenCount {
                    StatTile(value: Text(listens, format: .number), label: "Listens")
                }
                if let seconds = report.totalListeningTime {
                    StatTile(value: Text((seconds / 3600).rounded(), format: .number), label: "Hours")
                }
                if let artists = report.totalArtistsCount {
                    StatTile(value: Text(artists, format: .number), label: "Artists")
                }
                if let discovered = report.totalNewArtistsDiscovered {
                    StatTile(value: Text(discovered, format: .number), label: "New Artists")
                }
                if let day = report.dayOfWeek {
                    StatTile(value: Text(day), label: "Favorite Day")
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), alignment: .top)], spacing: 20) {
                if let artists = report.topArtists, !artists.isEmpty {
                    StatsCard(title: "Top Artists") {
                        ForEach(Array(artists.prefix(10).enumerated()), id: \.element.id) { index, artist in
                            RankedRow(rank: index + 1, title: artist.artistName, showsArt: false, count: artist.listenCount,
                                      link: .artist(artist.artistMbid))
                        }
                    }
                }
                if let tracks = report.topRecordings, !tracks.isEmpty {
                    StatsCard(title: "Top Tracks") {
                        ForEach(Array(tracks.prefix(10).enumerated()), id: \.element.id) { index, track in
                            RankedRow(rank: index + 1, title: track.trackName, subtitle: track.artistName,
                                      art: track.coverArt, count: track.listenCount, link: .recording(track.recordingMbid))
                        }
                    }
                }
                if let albums = report.topReleaseGroups, !albums.isEmpty {
                    StatsCard(title: "Top Albums") {
                        ForEach(Array(albums.prefix(10).enumerated()), id: \.element.id) { index, album in
                            RankedRow(rank: index + 1, title: album.releaseGroupName, subtitle: album.artistName,
                                      art: album.coverArt, count: album.listenCount, link: .album(album.releaseGroupMbid))
                        }
                    }
                }
                if let genres = report.topGenres, !genres.isEmpty {
                    StatsCard(title: "Top Genres") {
                        ForEach(genres.prefix(10)) { genre in
                            GenreRow(genre: genre)
                        }
                    }
                }
            }
        }
    }
}
