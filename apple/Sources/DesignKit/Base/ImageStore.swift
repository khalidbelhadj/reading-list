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
/// never disappears because a fetch failed or the device is offline. A failed
/// fetch is tried again within seconds, then up to a minute apart.
@MainActor
enum ImageStore {
    static let freshFor: TimeInterval = 60 * 60
    static let longestRetry: TimeInterval = 60

    private static let images = NSCache<NSURL, PlatformImage>()
    /// When each image was last fetched, or a fetch last tried, this launch or a stored copy's date.
    private static var checkedAt: [URL: Date] = [:]
    /// Fetches in a row that got no answer (offline, timed out, a server error).
    private static var failures: [URL: Int] = [:]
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

    /// The stored copy of the best source that has one.
    static func stored(firstOf sources: [URL]) async -> PlatformImage? {
        for source in sources {
            if let image = await stored(source) { return image }
        }
        return nil
    }

    /// A newer copy from the best source that can be drawn; nil when what is stored is the best there is.
    static func refreshed(firstOf sources: [URL]) async -> PlatformImage? {
        for source in sources {
            if let image = await refreshed(source) { return image }
            if inMemory(source) != nil { return nil }
        }
        return nil
    }

    /// When the network may be asked for `url` again.
    static func nextFetch(_ url: URL) -> Date {
        guard let checked = checkedAt[url] else { return .distantPast }
        return checked.addingTimeInterval(wait(afterFailures: failures[url] ?? 0))
    }

    /// An hour after an answer; after failures 5 seconds, then 10, 20, 40 and a minute from there on.
    static func wait(afterFailures count: Int) -> TimeInterval {
        count == 0 ? freshFor : min(5 * pow(2, Double(count - 1)), longestRetry)
    }

    /// A newer copy when the stored one is over an hour old or missing; nil
    /// when there is nothing newer (still fresh, or the fetch failed).
    static func refreshed(_ url: URL) async -> PlatformImage? {
        if let running = fetches[url] { return await running.value }
        guard nextFetch(url) <= .now else { return nil }
        let task = Task { await fetch(url) }
        fetches[url] = task
        let image = await task.value
        fetches[url] = nil
        return image
    }

    private static func fetch(_ url: URL) async -> PlatformImage? {
        defer { checkedAt[url] = .now }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        let answer = try? await URLSession.shared.data(for: request)
        let status = (answer?.1 as? HTTPURLResponse)?.statusCode ?? 200
        guard let data = answer?.0, let image = PlatformImage(data: data) else {
            // A good answer that can't be drawn (an SVG on iPhone) will not change by asking again soon.
            let answered = answer != nil && (200..<300).contains(status)
            failures[url] = answered ? nil : (failures[url] ?? 0) + 1
            return nil
        }
        failures[url] = nil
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
