import AppKit
import CoreServices
import Foundation
import os
import ScrobblemaxxCore

let log = Logger(subsystem: "com.fr.LastfmScrobbler", category: "music")

/// Talks to Music.app via AppleScript for things the playerInfo notification doesn't carry
/// (playback position, artwork). Never launches Music: every script is guarded by a running check.
final class MusicBridge: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.fr.LastfmScrobbler.MusicBridge")
    /// Compiled scripts reused across polls; accessed only on `queue`.
    private var compiledScripts: [String: NSAppleScript] = [:]
    /// Set when the user declined the Automation prompt (error -1743); we then stop asking.
    private(set) var denied = false

    enum Access: Equatable {
        case granted, denied, notDetermined, musicNotRunning
    }

    /// Checks (and with `ask`, requests) permission to control Music. `ask` may show the system
    /// prompt and blocks until the user answers, so it runs on the bridge queue.
    func checkAccess(ask: Bool) async -> Access {
        await async { [self] in
            let target = NSAppleEventDescriptor(bundleIdentifier: "com.apple.Music")
            let status = AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, ask)
            switch Int(status) {
            case Int(noErr):
                denied = false
                return .granted
            case errAEEventNotPermitted:
                denied = true
                return .denied
            case errAEEventWouldRequireUserConsent:
                return .notDetermined
            case procNotFound:
                return .musicNotRunning
            default:
                return .notDetermined
            }
        } ?? .notDetermined
    }

    static var isMusicRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty
    }

    /// True when the kernel boot args (e.g. OpenCore/Hackintosh `amfi_get_out_of_my_way=0x1`) make
    /// macOS deny Automation without ever showing the prompt. Reads `kern.bootargs`, which needs no
    /// privileges and shows no prompt; returns false if it can't be read.
    static var automationPromptsSuppressed: Bool {
        var size = 0
        guard sysctlbyname("kern.bootargs", nil, &size, nil, 0) == 0, size > 0 else { return false }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctlbyname("kern.bootargs", &buffer, &size, nil, 0) == 0 else { return false }
        let bootArgs = String(decoding: buffer.prefix(min(size, buffer.count)).prefix { $0 != 0 }, as: UTF8.self)
        return BootArgs.suppressesAutomationPrompts(bootArgs)
    }

    private func run(_ command: String, cache: Bool = true) -> NSAppleEventDescriptor? {
        guard Self.isMusicRunning, !denied else { return nil }
        let script: NSAppleScript
        if let cached = compiledScripts[command] {
            script = cached
        } else {
            // Multi-line commands need a tell block; single commands keep the one-line form.
            let source = command.contains("\n") ? """
            if application "Music" is running then
                tell application "Music"
                    \(command)
                end tell
            end if
            """ : """
            if application "Music" is running then
                tell application "Music" to \(command)
            end if
            """
            guard let created = NSAppleScript(source: source) else { return nil }
            var compileError: NSDictionary?
            guard created.compileAndReturnError(&compileError) else {
                if let compileError {
                    let code = compileError[NSAppleScript.errorNumber] as? Int ?? 0
                    log.error("AppleScript \(command, privacy: .public) compile failed: \(code) \(compileError[NSAppleScript.errorMessage] as? String ?? "", privacy: .public)")
                }
                return nil
            }
            if cache { compiledScripts[command] = created }
            script = created
        }
        var error: NSDictionary?
        let result = script.executeAndReturnError(&error)
        if let error {
            let code = error[NSAppleScript.errorNumber] as? Int ?? 0
            log.error("AppleScript \(command, privacy: .public) failed: \(code) \(error[NSAppleScript.errorMessage] as? String ?? "", privacy: .public)")
            if code == -1743 {
                denied = true
            } else {
                compiledScripts.removeValue(forKey: command)
            }
            return nil
        }
        return result
    }

    private func async<T>(_ work: @escaping () -> T?) async -> T? {
        await withCheckedContinuation { cont in
            queue.async { cont.resume(returning: work()) }
        }
    }

    /// Plays a song from the Music library matching the title and artist, if Music is open and
    /// has one. Returns `false` when nothing was played (Music closed, no match, or no access).
    func playLibraryTrack(title: String, artist: String) async -> Bool {
        let command = """
        set matches to (every track of library playlist 1 whose name is "\(Self.escaped(title))" and artist is "\(Self.escaped(artist))")
                    if matches is {} then return false
                    play item 1 of matches
                    return true
        """
        return await async { [self] in
            run(command, cache: false)?.booleanValue
        } ?? false
    }

    /// Escapes text for use inside an AppleScript string literal.
    private static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }

    func playerPosition() async -> Double? {
        await async { [self] in
            guard let d = run("get player position"), d.descriptorType != typeNull else { return nil }
            return d.doubleValue
        }
    }

    func currentArtworkData() async -> Data? {
        await async { [self] in
            guard let d = run("get raw data of artwork 1 of current track") else { return nil }
            let data = d.data
            return data.isEmpty ? nil : data
        }
    }

    struct Snapshot {
        var track: Track?
        var state: PlayerState
        var position: Double
    }

    /// Full current state — used at launch, since Music only notifies on changes.
    func snapshot() async -> Snapshot? {
        await async { [self] in
            guard let list = run("""
                get {player state as string, player position, name of current track, artist of current track, \
                album of current track, album artist of current track, duration of current track, \
                persistent ID of current track}
                """), list.numberOfItems >= 8
            else { return nil }
            func str(_ i: Int) -> String? { list.atIndex(i)?.stringValue }
            let state: PlayerState = switch str(1) {
                case "playing": .playing
                case "paused": .paused
                default: .stopped
            }
            guard let title = str(3), !title.isEmpty, let artist = str(4), !artist.isEmpty else {
                return Snapshot(track: nil, state: state, position: 0)
            }
            // AppleScript gives the persistent ID as hex; the notification gives the same 64 bits as a number.
            let pid = str(8).flatMap { UInt64($0, radix: 16) }.map { String(Int64(bitPattern: $0)) }
            let track = Track(artist: artist, title: title, album: str(5), albumArtist: str(6),
                              duration: list.atIndex(7)?.doubleValue ?? 0, persistentID: pid)
            return Snapshot(track: track, state: state, position: list.atIndex(2)?.doubleValue ?? 0)
        }
    }
}
