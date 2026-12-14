/// The parts of ListenBrainz's Year in Music report the app shows.
public struct YearInMusic: Decodable, Hashable, Sendable {
    public var totalListenCount: Int?
    public var totalArtistsCount: Int?
    public var totalNewArtistsDiscovered: Int?
    public var totalRecordingsCount: Int?
    /// Seconds.
    public var totalListeningTime: Double?
    public var dayOfWeek: String?
    public var topArtists: [TopArtist]?
    public var topRecordings: [TopRecording]?
    public var topReleaseGroups: [TopReleaseGroup]?
    public var topGenres: [GenreShare]?
}
