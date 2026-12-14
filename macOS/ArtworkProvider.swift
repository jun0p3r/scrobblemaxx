import AppKit
import CryptoKit
import Foundation
import ImageIO
import ScrobblemaxxCore

/// Finds album art (Music.app → Last.fm → iTunes Search) and caches it in memory and on disk.
@MainActor
final class ArtworkProvider {
    static let shared = ArtworkProvider()

    /// Decode targets so small list thumbnails don't allocate panel-sized bitmaps
    /// or evict each other from a tiny shared cache.
    enum Size: Int, Sendable {
        /// Menu-bar panel blurred backdrop (340 pt at 2×).
        case panel = 680
        /// Listens browser rows and recent-scrobble menu thumbnails (up to 44 pt at 2–3×).
        case thumbnail = 128
    }

    private let panelCache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 12
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()

    private let thumbnailCache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 200
        cache.totalCostLimit = 16 * 1024 * 1024
        return cache
    }()

    /// Covers that couldn't be found, and when. They're skipped for `missRetryInterval`, then
    /// looked up again, so a cover missed while offline doesn't stay missing until relaunch.
    private var misses: [String: Date] = [:]
    private static let missRetryInterval: TimeInterval = 15 * 60
    /// Coalesces concurrent network fetches for multiple tracks from the same album.
    private var inFlightRaw: [String: Task<Data?, Never>] = [:]
    private var lastfmAlbumArtUnavailable = false

    private nonisolated static let hexDigits: [UInt8] = Array("0123456789abcdef".utf8)

    func resetLastfmAvailability() {
        lastfmAlbumArtUnavailable = false
    }

    private let dir: URL = {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LastfmScrobbler/Artwork", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    static func key(for track: Track) -> String {
        let artist = (track.albumArtist?.isEmpty == false ? track.albumArtist! : track.artist).lowercased()
        let album = (track.album?.isEmpty == false ? track.album! : track.title).lowercased()
        return artist + "|" + album
    }

    private nonisolated static func fileURL(for key: String, in dir: URL) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8))
        var chars = [UInt8]()
        chars.reserveCapacity(32)
        for byte in digest.prefix(16) {
            chars.append(hexDigits[Int(byte >> 4)])
            chars.append(hexDigits[Int(byte & 0x0f)])
        }
        return dir.appendingPathComponent(String(decoding: chars, as: UTF8.self))
    }

    private func cache(for size: Size) -> NSCache<NSString, NSImage> {
        switch size {
        case .panel: panelCache
        case .thumbnail: thumbnailCache
        }
    }

    private func storeInMemory(_ cgImage: CGImage, forKey key: String, size: Size) -> NSImage {
        let img = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
        let cost = cgImage.bytesPerRow * cgImage.height
        cache(for: size).setObject(img, forKey: key as NSString, cost: cost)
        return img
    }

    /// Fast O(1) in-memory lookup safe to call synchronously from SwiftUI `body`.
    func memoryCached(for track: Track, size: Size = .panel) -> NSImage? {
        cache(for: size).object(forKey: Self.key(for: track) as NSString)
    }

    /// Async lookup — checks memory first, then reads and decodes from disk off the main thread.
    func cached(for track: Track, size: Size = .panel) async -> NSImage? {
        let key = Self.key(for: track)
        if let img = cache(for: size).object(forKey: key as NSString) { return img }
        let directory = dir
        let maxPixelSize = size.rawValue
        let decoded = await Task.detached(priority: .userInitiated) {
            Self.loadCGImageFromDisk(key: key, in: directory, maxPixelSize: maxPixelSize)
        }.value
        guard let decoded else { return nil }
        return storeInMemory(decoded, forKey: key, size: size)
    }

    /// Decodes image data straight to a downsampled bitmap, so neither the full-size
    /// decode nor the original compressed bytes stay in memory or get uploaded to the GPU.
    private nonisolated static func displayCGImage(from data: Data, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private nonisolated static func loadCGImageFromDisk(key: String, in dir: URL, maxPixelSize: Int) -> CGImage? {
        guard let data = try? Data(contentsOf: fileURL(for: key, in: dir)) else { return nil }
        return displayCGImage(from: data, maxPixelSize: maxPixelSize)
    }

    func fetch(for track: Track, musicData: Data?, client: LastfmClient?, size: Size = .panel) async -> NSImage? {
        if let img = await cached(for: track, size: size) { return img }
        let key = Self.key(for: track)

        if let musicData, let img = await store(musicData, key: key, size: size, writeToDisk: true) { return img }
        if let missed = misses[key], Date.now.timeIntervalSince(missed) < Self.missRetryInterval { return nil }

        let task: Task<Data?, Never>
        if let existing = inFlightRaw[key] {
            task = existing
        } else {
            let newTask = Task<Data?, Never> {
                await self.downloadAndPersist(for: track, key: key, client: client)
            }
            inFlightRaw[key] = newTask
            task = newTask
        }

        let data = await task.value
        if inFlightRaw[key] == task { inFlightRaw.removeValue(forKey: key) }

        guard let data else { return nil }
        if let img = cache(for: size).object(forKey: key as NSString) { return img }
        return await store(data, key: key, size: size, writeToDisk: false)
    }

    private nonisolated static func isValidImageData(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
        return CGImageSourceGetCount(source) > 0
    }

    private func downloadAndPersist(for track: Track, key: String, client: LastfmClient?) async -> Data? {
        var downloaded: Data?
        if !lastfmAlbumArtUnavailable, let client, let album = track.album, !album.isEmpty {
            do {
                if let url = try await client.albumImageURL(artist: track.albumArtist ?? track.artist, album: album),
                   let data = try? await download(url),
                   Self.isValidImageData(data) {
                    downloaded = data
                }
            } catch let error as LastfmError where error.isProRequired {
                lastfmAlbumArtUnavailable = true
            } catch {
                // Fall through to iTunes Search.
            }
        }
        if downloaded == nil,
           let url = await iTunesArtworkURL(for: track),
           let data = try? await download(url),
           Self.isValidImageData(data) {
            downloaded = data
        }
        guard let data = downloaded else {
            misses[key] = .now
            return nil
        }
        let directory = dir
        await Task.detached(priority: .utility) {
            try? data.write(to: Self.fileURL(for: key, in: directory), options: .atomic)
        }.value
        return data
    }

    private func store(_ data: Data, key: String, size: Size, writeToDisk: Bool) async -> NSImage? {
        let directory = dir
        let maxPixelSize = size.rawValue
        let decoded = await Task.detached(priority: .userInitiated) {
            let cgImage = Self.displayCGImage(from: data, maxPixelSize: maxPixelSize)
            if writeToDisk, cgImage != nil {
                try? data.write(to: Self.fileURL(for: key, in: directory), options: .atomic)
            }
            return cgImage
        }.value
        guard let decoded else { return nil }
        return storeInMemory(decoded, forKey: key, size: size)
    }

    private func download(_ url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    private func iTunesArtworkURL(for track: Track) async -> URL? {
        let hasAlbum = track.album?.isEmpty == false
        var comps = URLComponents(string: "https://itunes.apple.com/search")!
        comps.queryItems = [
            URLQueryItem(name: "term", value: "\(track.artist) \(hasAlbum ? track.album! : track.title)"),
            URLQueryItem(name: "entity", value: hasAlbum ? "album" : "song"),
            URLQueryItem(name: "limit", value: "1"),
        ]
        guard let url = comps.url,
              let data = try? await download(url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let first = (json["results"] as? [[String: Any]])?.first,
              let small = first["artworkUrl100"] as? String
        else { return nil }
        return URL(string: small.replacingOccurrences(of: "100x100", with: "600x600"))
    }

    /// Average perceived brightness (0 = black, 1 = white), used to decide how much to
    /// darken the blurred background so white text stays readable.
    static func luminance(of image: NSImage) -> Double {
        let side = 16
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return 0.5 }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()

        var total = 0.0
        for x in 0..<side {
            for y in 0..<side {
                guard let c = rep.colorAt(x: x, y: y) else { continue }
                total += 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent
            }
        }
        return total / Double(side * side)
    }
}
