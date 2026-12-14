import Foundation
import ScrobblemaxxCore
import Testing

/// Decodes trimmed copies of real ListenBrainz responses, with the same strategy the client uses.
@Suite("ListenBrainz models")
struct ListenBrainzModelTests {
    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(T.self, from: Data(json.utf8))
    }

    @Test("Top recording with cover art")
    func topRecording() throws {
        let recording = try decode(TopRecording.self, """
        {"artist_name":"Mildlife","caa_id":38857212408,"caa_release_mbid":"cabc872d-2818-4549-888b-e1896e47ca9e",
         "listen_count":19,"recording_mbid":"29ac9f4e","release_name":"Chorus","track_name":"Yourself"}
        """)
        #expect(recording.listenCount == 19)
        #expect(recording.coverArt?.url()?.absoluteString
            == "https://coverartarchive.org/release/cabc872d-2818-4549-888b-e1896e47ca9e/38857212408-250.jpg")
    }

    @Test("Playlist with tracks, HTML annotation, and microsecond date")
    func playlist() throws {
        let playlist = try decode(Playlist.self, """
        {"annotation":"<p>We made this <b>Daily Jams</b>\\n playlist.</p>","creator":"troi-bot",
         "date":"2026-12-09T23:15:44.188790+00:00",
         "identifier":"https://listenbrainz.org/playlist/75067970-3c8c-4cbe-8d90-821619b5f56e",
         "title":"Daily Jams","track":[
           {"album":"Safe in the Steep Cliffs","creator":"Emancipator","duration":191000,
            "identifier":["https://musicbrainz.org/recording/abc"],"title":"Siren"},
           {"creator":"Somebody","identifier":"https://musicbrainz.org/recording/def","title":"Single"}]}
        """)
        #expect(playlist.mbid == "75067970-3c8c-4cbe-8d90-821619b5f56e")
        #expect(playlist.plainAnnotation == "We made this Daily Jams playlist.")
        #expect(playlist.created == Date(timeIntervalSince1970: 1_796_858_144))
        #expect(playlist.track.map(\.id) == ["https://musicbrainz.org/recording/abc", "https://musicbrainz.org/recording/def"])
    }

    @Test("Playlist summary without a track list")
    func playlistSummary() throws {
        let playlist = try decode(Playlist.self, """
        {"title": "Weekly Jams", "identifier": "https://listenbrainz.org/playlist/abc/",
         "creator": "listenbrainz", "date": "2026-12-07T00:00:00.000000+00:00"}
        """)
        #expect(playlist.track.isEmpty)
        #expect(playlist.mbid == "abc")
    }

    @Test("Loved recording with track metadata")
    func feedback() throws {
        let item = try decode(RecordingFeedback.self, """
        {"created":1741972335,"recording_mbid":"40313583","recording_msid":null,"score":1,
         "track_metadata":{"artist_name":"Kaskade","release_name":"Dynasty","track_name":"Fire in Your New Shoes",
          "mbid_mapping":{"caa_id":41056227006,"caa_release_mbid":"9f86d1bd","recording_mbid":"40313583"}}}
        """)
        #expect(item.trackMetadata?.trackName == "Fire in Your New Shoes")
        #expect(item.trackMetadata?.mbidMapping?.coverArt?.caaID == 41_056_227_006)
    }

    @Test("Follow feed event and similar user")
    func socialModels() throws {
        let event = try decode(FeedEvent.self, """
        {"created":1700000000,"event_type":"follow","id":7,"user_name":"rob",
         "metadata":{"user_name_0":"rob","user_name_1":"mr_monkey","type":"follow","relationship_type":"follow"}}
        """)
        #expect(event.metadata.userName1 == "mr_monkey")
        let user = try decode(SimilarUser.self, #"{"similarity":0.55,"user_name":"Violet&Red"}"#)
        #expect(user.userName == "Violet&Red")
    }

    @Test("Listen records whether it is linked to MusicBrainz")
    func linkedListen() {
        let linked = RemoteListen(json: [
            "listened_at": 1, "recording_msid": "m",
            "track_metadata": ["artist_name": "A", "track_name": "T",
                               "mbid_mapping": ["recording_mbid": "r", "caa_id": 5, "caa_release_mbid": "rel"]],
        ])
        let unlinked = RemoteListen(json: [
            "listened_at": 2, "track_metadata": ["artist_name": "A", "track_name": "U"],
        ])
        #expect(linked?.isLinked == true)
        #expect(linked?.coverArt == CoverArtRef(releaseMBID: "rel", caaID: 5))
        #expect(unlinked?.isLinked == false)
    }

    @Test("Listening activity keeps only the current period")
    func currentPeriod() {
        func month(_ year: Int, _ month: Int) -> ListeningActivity {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "UTC")!
            let start = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
            let ts = Int(start.timeIntervalSince1970)
            return ListeningActivity(fromTs: ts, toTs: ts + 86_399, timeRange: "\(year)-\(month)", listenCount: month)
        }
        let items = (1...12).map { month(2025, $0) } + (1...9).map { month(2026, $0) }
        let thisYear = ListeningActivity.currentPeriod(of: items, range: .thisYear)
        #expect(thisYear.count == 9)
        #expect(thisYear.first?.timeRange == "2026-1")
        #expect(ListeningActivity.currentPeriod(of: items, range: .allTime).count == 21)
    }

    @Test("Quarter activity keeps all 3 months across quarter and year boundaries")
    func quarterAcrossBoundaries() {
        func month(_ year: Int, _ month: Int) -> ListeningActivity {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "UTC")!
            let start = calendar.date(from: DateComponents(year: year, month: month, day: 15))!
            let ts = Int(start.timeIntervalSince1970)
            return ListeningActivity(fromTs: ts, toTs: ts + 86_399, timeRange: "\(year)-\(month)", listenCount: 1)
        }
        // Two quarters ending Jan 2026: Aug–Oct 2025 (previous) + Nov 2025–Jan 2026 (current).
        let items = [month(2025, 8), month(2025, 9), month(2025, 10),
                     month(2025, 11), month(2025, 12), month(2026, 1)]
        let current = ListeningActivity.currentPeriod(of: items, range: .quarter)
        #expect(current.map(\.timeRange) == ["2025-11", "2025-12", "2026-1"])
    }

    @Test("Activity periods chart on their own calendar day in any time zone")
    func localStart() {
        let december1UTC = ListeningActivity(fromTs: 1_796_083_200, toTs: 1_796_169_599, timeRange: "Dec 1", listenCount: 3)
        let day = Calendar.current.dateComponents([.year, .month, .day], from: december1UTC.localStart)
        #expect(day.year == 2026 && day.month == 12 && day.day == 1)
    }
}
