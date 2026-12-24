import DesignKit
import Foundation
import ImageIO
import OSLog
import ReadingCore

/// Favicons for the list widget, kept as files in the App Group so a timeline
/// rebuild does not fetch them again. A widget cannot load images while it
/// draws, so they are fetched here, while the timeline is built.
enum FaviconCache {
    private static let logger = Logger(subsystem: "com.khalidbelhadj.readinglist", category: "widgets")

    static func data(stored: String?, url: String) async -> Data? {
        for source in faviconURLs(stored: stored, url: url) {
            if let data = await data(from: source) { return data }
        }
        return nil
    }

    private static func data(from source: URL) async -> Data? {
        let file = directory()?.appending(path: fileName(for: source))
        if let file, let cached = try? Data(contentsOf: file), canDraw(cached) { return cached }
        var request = URLRequest(url: source)
        request.timeoutInterval = 4
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200, canDraw(data) else { return nil }
            if let file { try? data.write(to: file) }
            return data
        } catch {
            logger.info("favicon fetch failed: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// Whether it is an image a widget can draw, which an SVG is not.
    private static func canDraw(_ data: Data) -> Bool {
        guard let image = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
        return CGImageSourceGetCount(image) > 0
    }

    /// Stable across launches (`hashValue` is not).
    private static func fileName(for source: URL) -> String {
        String(source.absoluteString.map { $0.isLetter || $0.isNumber ? $0 : "_" }.suffix(120))
    }

    private static func directory() -> URL? {
        guard
            let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedState.appGroup)
        else { return nil }
        let folder = base.appending(path: "favicons")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}
