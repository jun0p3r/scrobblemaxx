import Foundation
import ScrobblemaxxCore
import Testing

@Suite("PlayCountDiffEngine")
struct PlayCountDiffEngineTests {
    @Test("Detects single play count increment with start-time calculation")
    func singleIncrement() {
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let t1 = Date(timeIntervalSince1970: 1_700_001_000)
        let track = Track(artist: "Boards of Canada", title: "Roygbiv", album: "Music Has the Right to Children", duration: 151, persistentID: "101")

        let baseline = PlayCountDiffEngine.makeSnapshot(
            from: [LibrarySongEntry(persistentID: "101", track: track, playCount: 4, lastPlayedDate: t0)],
            now: t0
        )

        let detected = PlayCountDiffEngine.diff(
            previous: baseline,
            current: [LibrarySongEntry(persistentID: "101", track: track, playCount: 5, lastPlayedDate: t1)],
            now: t1.addingTimeInterval(60)
        )

        #expect(detected.count == 1)
        #expect(detected.first?.scrobble.track.title == "Roygbiv")
        #expect(detected.first?.scrobble.timestamp == Int(t1.timeIntervalSince1970 - 151))
    }

    @Test("Spaces multiple plays backward and caps anomalous deltas")
    func multiplePlaysAndCap() {
        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
        let latest = Date(timeIntervalSince1970: 1_700_010_000)
        let track = Track(artist: "Daft Punk", title: "Digital Love", duration: 300, persistentID: "202")

        let baseline = PlayCountDiffEngine.makeSnapshot(
            from: [LibrarySongEntry(persistentID: "202", track: track, playCount: 1, lastPlayedDate: baseDate)],
            now: baseDate
        )

        let detected = PlayCountDiffEngine.diff(
            previous: baseline,
            current: [LibrarySongEntry(persistentID: "202", track: track, playCount: 50, lastPlayedDate: latest)],
            maxDeltaPerTrack: 3,
            now: latest.addingTimeInterval(30)
        )

        #expect(detected.count == 3)
        // Newest-first ordering with 300s spacing
        #expect(detected[0].scrobble.timestamp == Int(latest.timeIntervalSince1970 - 300))
        #expect(detected[1].scrobble.timestamp == Int(latest.timeIntervalSince1970 - 600))
        #expect(detected[2].scrobble.timestamp == Int(latest.timeIntervalSince1970 - 900))
    }

    @Test("Detects plays of short tracks (no 30-second minimum)")
    func detectsShortTracks() {
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let shortTrack = Track(artist: "Interlude", title: "Intro", duration: 26, persistentID: "303")
        let baseline = PlayCountDiffEngine.makeSnapshot(
            from: [LibrarySongEntry(persistentID: "303", track: shortTrack, playCount: 0, lastPlayedDate: nil)],
            now: t0
        )

        let detected = PlayCountDiffEngine.diff(
            previous: baseline,
            current: [LibrarySongEntry(persistentID: "303", track: shortTrack, playCount: 2, lastPlayedDate: t0.addingTimeInterval(120))],
            now: t0.addingTimeInterval(200)
        )

        #expect(detected.count == 2)
    }

    @Test("Handles newly added tracks based on baseline timestamp")
    func newlyAddedTracks() {
        let baselineDate = Date(timeIntervalSince1970: 1_700_000_000)
        let baseline = PlayCountSnapshot(capturedAt: baselineDate, items: [:])

        let oldSynced = Track(artist: "Artist A", title: "Old Track", duration: 200, persistentID: "old")
        let freshAdded = Track(artist: "Artist B", title: "New Track", duration: 200, persistentID: "new")

        let detected = PlayCountDiffEngine.diff(
            previous: baseline,
            current: [
                LibrarySongEntry(persistentID: "old", track: oldSynced, playCount: 10, lastPlayedDate: baselineDate.addingTimeInterval(-3600)),
                LibrarySongEntry(persistentID: "new", track: freshAdded, playCount: 1, lastPlayedDate: baselineDate.addingTimeInterval(600)),
            ],
            now: baselineDate.addingTimeInterval(900)
        )

        #expect(detected.count == 1)
        #expect(detected.first?.persistentID == "new")
    }

    @Test("Applies saved metadata corrections to detected plays")
    func appliesCorrections() {
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let raw = Track(artist: "Radiohead", title: "Let Down (Remastered)", album: "OK Computer", duration: 299, persistentID: "404")
        var fixed = raw
        fixed.title = "Let Down"
        let corrections = [ScrobbleStore.correctionKey(for: raw): fixed]

        let baseline = PlayCountDiffEngine.makeSnapshot(
            from: [LibrarySongEntry(persistentID: "404", track: raw, playCount: 2, lastPlayedDate: t0)],
            now: t0
        )

        let detected = PlayCountDiffEngine.diff(
            previous: baseline,
            current: [LibrarySongEntry(persistentID: "404", track: raw, playCount: 3, lastPlayedDate: t0.addingTimeInterval(500))],
            corrections: corrections,
            now: t0.addingTimeInterval(600)
        )

        #expect(detected.count == 1)
        #expect(detected.first?.original.title == "Let Down (Remastered)")
        #expect(detected.first?.scrobble.track.title == "Let Down")
    }

    @Test("Merging baseline preserves offloaded track entries")
    func mergePreservesOffloaded() {
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let offloaded = Track(artist: "A", title: "Offloaded", duration: 200, persistentID: "off")
        let kept = Track(artist: "B", title: "Kept", duration: 200, persistentID: "kept")

        let initial = PlayCountDiffEngine.makeSnapshot(
            from: [
                LibrarySongEntry(persistentID: "off", track: offloaded, playCount: 7, lastPlayedDate: t0),
                LibrarySongEntry(persistentID: "kept", track: kept, playCount: 1, lastPlayedDate: t0),
            ],
            now: t0
        )

        let merged = PlayCountDiffEngine.mergeBaseline(
            initial,
            with: [LibrarySongEntry(persistentID: "kept", track: kept, playCount: 2, lastPlayedDate: t0.addingTimeInterval(300))],
            now: t0.addingTimeInterval(400)
        )

        #expect(merged.items["off"]?.playCount == 7)
        #expect(merged.items["kept"]?.playCount == 2)
    }
}

@Suite("ListenBrainzClient & Credentials")
struct ClientAndCredentialsTests {
    @Test("Normalizes official and self-hosted Maloja URLs")
    func urlNormalization() {
        #expect(ListenBrainzClient.normalizedBaseURL(from: "")?.absoluteString == "https://api.listenbrainz.org")
        #expect(
            ListenBrainzClient.normalizedBaseURL(from: "https://maloja.example.com/apis/listenbrainz/1/submit-listens")?.absoluteString
                == "https://maloja.example.com/apis/listenbrainz"
        )
        #expect(
            ListenBrainzClient.normalizedBaseURL(from: "http://localhost:42010/apis/listenbrainz/1/")?.absoluteString
                == "http://localhost:42010/apis/listenbrainz"
        )
        #expect(ListenBrainzClient.normalizedBaseURL(from: "ftp://invalid.example.com") == nil)
    }

    @Test("Recognizes a web page returned in place of API data")
    func recognizesWebPages() throws {
        let url = try #require(URL(string: "https://api.listenbrainz.org/1/stats"))
        let html = try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                                                headerFields: ["Content-Type": "text/html; charset=utf-8"]))
        #expect(ListenBrainzClient.isWebPage(html, data: Data()))
        let unlabeled = try #require(HTTPURLResponse(url: url, statusCode: 503, httpVersion: nil, headerFields: nil))
        #expect(ListenBrainzClient.isWebPage(unlabeled, data: Data("  <!DOCTYPE html><html>".utf8)))
        let json = try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                                                headerFields: ["Content-Type": "application/json"]))
        #expect(!ListenBrainzClient.isWebPage(json, data: Data("{\"payload\": {}}".utf8)))
    }

    @Test("Derives web profile URL for ListenBrainz and self-hosted servers")
    func profileURLs() {
        let official = ListenBrainzClient(baseURL: ListenBrainzClient.defaultEndpoint, token: "tok")
        #expect(official.profileURL(username: "alice")?.absoluteString == "https://listenbrainz.org/user/alice/")

        let malojaBase = ListenBrainzClient.normalizedBaseURL(from: "https://music.home.arpa/apis/listenbrainz/1/")!
        let maloja = ListenBrainzClient(baseURL: malojaBase, token: "tok")
        #expect(maloja.isOfficialServer == false)
        #expect(maloja.profileURL(username: "Maloja User")?.absoluteString == "https://music.home.arpa")
    }

    @Test("Decodes legacy Last.fm-only Credentials JSON cleanly")
    func legacyCredentialsDecode() throws {
        let legacyJSON = #"{"apiKey":"abc","apiSecret":"def","sessionKey":"sk123","username":"franco"}"#
        let creds = try JSONDecoder().decode(Credentials.self, from: Data(legacyJSON.utf8))
        #expect(creds.isLastfmLoggedIn)
        #expect(!creds.isListenBrainzLoggedIn)
        #expect(creds.isLoggedIn)
        #expect(creds.listenBrainzToken.isEmpty)
        #expect(creds.listenBrainzURL.isEmpty)
    }
}

@Suite("BootArgs")
struct BootArgsTests {
    @Test("Ordinary boot args don't suppress Automation prompts")
    func ordinaryBootArgs() {
        #expect(!BootArgs.suppressesAutomationPrompts(""))
        #expect(!BootArgs.suppressesAutomationPrompts("-v keepsyms=1"))
    }

    @Test("amfi_get_out_of_my_way suppresses prompts only when nonzero")
    func amfiGetOutOfMyWay() {
        #expect(BootArgs.suppressesAutomationPrompts("amfi_get_out_of_my_way=0x1"))
        #expect(!BootArgs.suppressesAutomationPrompts("amfi_get_out_of_my_way=0"))
    }

    @Test("amfi suppresses prompts only when bit 0x80 is set, hex or decimal")
    func amfiBitmask() {
        #expect(BootArgs.suppressesAutomationPrompts("amfi=0x80"))
        #expect(!BootArgs.suppressesAutomationPrompts("amfi=0x40"))
        #expect(BootArgs.suppressesAutomationPrompts("amfi=128"))
    }

    @Test("Malformed tokens are ignored")
    func malformedTokens() {
        #expect(!BootArgs.suppressesAutomationPrompts("amfi="))
        #expect(!BootArgs.suppressesAutomationPrompts("amfi=zz"))
    }

    @Test("Detects a real-world OpenCore boot-args string")
    func realWorldOpenCore() {
        #expect(BootArgs.suppressesAutomationPrompts(
            "-v debug=0x100 keepsyms=1 amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0"
        ))
    }
}

@Suite("ListensQuery")
struct ListensQueryTests {
    private let glass = Track(artist: "The Paper Cranes", title: "Glass Harbor", album: "Tidewater Lights", duration: 192)
    private let orbit = Track(artist: "Mesa Radio", title: "Low Orbit", album: "Satellite Summer", duration: 178)

    @Test("Parses a ListenBrainz listen payload")
    func parsesRemoteListen() {
        let json: [String: Any] = [
            "listened_at": 1_765_000_000,
            "recording_msid": "abc",
            "track_metadata": [
                "artist_name": "A Perfect Circle",
                "track_name": "3 Libras",
                "release_name": "Mer de Noms",
                "additional_info": ["duration_ms": 219_000],
            ],
        ]
        let listen = RemoteListen(json: json)
        #expect(listen?.track.title == "3 Libras")
        #expect(listen?.track.album == "Mer de Noms")
        #expect(listen?.track.duration == 219)
        #expect(listen?.recordingMSID == "abc")
    }

    @Test("Merges server and local listens newest first, dropping local duplicates")
    func mergeDedupes() {
        let remote = [RemoteListen(listenedAt: 200, track: glass, recordingMSID: "m1")]
        let history = [
            HistoryItem(original: glass, scrobble: Scrobble(track: glass, timestamp: 200), status: .sent),
            HistoryItem(original: orbit, scrobble: Scrobble(track: orbit, timestamp: 300), status: .queued),
        ]
        let merged = ListensQuery.merge(remote: remote, history: history, feedback: ["m1": .love])
        #expect(merged.map(\.title) == ["Low Orbit", "Glass Harbor"])
        #expect(merged[0].isPending)
        #expect(merged[1].source == .remote)
        #expect(merged[1].feedback == .love)
    }

    @Test("Keeps repeated server listens and gives each its own id")
    func mergeKeepsServerRepeats() {
        let remote = [
            RemoteListen(listenedAt: 200, track: glass, recordingMSID: "m1"),
            RemoteListen(listenedAt: 200, track: glass, recordingMSID: "m1"),
        ]
        let merged = ListensQuery.merge(remote: remote, history: [])
        #expect(merged.count == 2)
        #expect(Set(merged.map(\.id)).count == 2)
    }

    @Test("Filters by status and searches title, artist, and album")
    func filterAndSearch() {
        let entries = ListensQuery.merge(
            remote: [RemoteListen(listenedAt: 100, track: glass)],
            history: [HistoryItem(original: orbit, scrobble: Scrobble(track: orbit, timestamp: 50), status: .rejected)]
        )
        #expect(ListensQuery.apply(entries, search: "", filter: .failed).map(\.title) == ["Low Orbit"])
        #expect(ListensQuery.apply(entries, search: "tidewater", filter: .all).map(\.title) == ["Glass Harbor"])
        #expect(ListensQuery.apply(entries, search: "mesa", filter: .scrobbled).isEmpty)
    }

    @Test("Search ignores accents and case")
    func searchIgnoresDiacritics() {
        let beyonce = Track(artist: "Beyoncé", title: "Halo", duration: 261)
        let entries = ListensQuery.merge(remote: [RemoteListen(listenedAt: 1, track: beyonce)], history: [])
        #expect(ListensQuery.apply(entries, search: "beyonce", filter: .all).count == 1)
    }
}
