import Foundation
import os

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// Remote images (favicons, thumbnails) kept in memory and on disk. The
/// stored copy always shows at once; the network is asked only when it is
/// more than an hour old, and only a good answer replaces it, so an icon
/// never disappears because a fetch failed or the device is offline.
@MainActor
enum ImageStore {
    static let freshFor: TimeInterval = 60 * 60

    private static let images = NSCache<NSURL, PlatformImage>()
    /// When each image was last fetched, or a fetch last tried, this launch or a stored copy's date.
    private static var checkedAt: [URL: Date] = [:]
    private static var fetches: [URL: Task<PlatformImage?, Never>] = [:]

    /// The copy in memory, without waiting.
    static func inMemory(_ url: URL) -> PlatformImage? { images.object(forKey: url as NSURL) }

    /// The stored copy, from memory or else disk.
    static func stored(_ url: URL) async -> PlatformImage? {
        if let image = inMemory(url) { return image }
        let file = file(for: url)
        let read = await Task.detached(priority: .userInitiated) { () -> (Data, Date?)? in
            guard let data = try? Data(contentsOf: file) else { return nil }
            let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            return (data, date)
        }.value
        guard let (data, date) = read, let image = PlatformImage(data: data) else { return nil }
        images.setObject(image, forKey: url as NSURL)
        if checkedAt[url] == nil { checkedAt[url] = date }
        return image
    }

    /// A newer copy when the stored one is over an hour old or missing; nil
    /// when there is nothing newer (still fresh, or the fetch failed).
    static func refreshed(_ url: URL) async -> PlatformImage? {
        if let checked = checkedAt[url], Date.now.timeIntervalSince(checked) < freshFor { return nil }
        if let running = fetches[url] { return await running.value }
        let fetch = Task { await fetch(url) }
        fetches[url] = fetch
        let image = await fetch.value
        fetches[url] = nil
        return image
    }

    private static func fetch(_ url: URL) async -> PlatformImage? {
        checkedAt[url] = .now
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        guard let (data, response) = try? await URLSession.shared.data(for: request),
            let image = PlatformImage(data: data)
        else { return nil }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 200
        // An error page's stand-in (Google's globe for an unknown site) never replaces a real icon.
        if !(200..<300).contains(status), inMemory(url) != nil { return nil }
        images.setObject(image, forKey: url as NSURL)
        let file = file(for: url)
        Task.detached(priority: .utility) {
            do {
                try FileManager.default.createDirectory(
                    at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: file, options: .atomic)
            } catch {
                Logger(subsystem: "ReadingList", category: "ImageStore")
                    .error("Could not keep an image: \(error.localizedDescription, privacy: .public)")
            }
        }
        return image
    }

    // MARK: Disk

    private static let folder = URL.cachesDirectory
        // The app's own folder: outside a sandbox the caches directory is the whole user's.
        .appending(path: Bundle.main.bundleIdentifier ?? "ReadingList", directoryHint: .isDirectory)
        .appending(path: "Images", directoryHint: .isDirectory)

    private static func file(for url: URL) -> URL {
        // FNV-1a: stable across launches, unlike `hashValue`.
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in url.absoluteString.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return folder.appending(path: String(hash, radix: 16))
    }
}
