import SwiftUI

/// Where an item's favicon can come from, best first: the stored one, then
/// Google's favicon service for the item's host. The second also stands in for
/// a stored icon that can't be drawn: the iPhone reads no SVG, and icons move.
public func faviconURLs(stored: String? = nil, url: String) -> [URL] {
    var sources: [URL] = []
    if let stored, let storedURL = URL(string: stored) { sources.append(storedURL) }
    if let host = URL(string: url)?.host, !host.isEmpty,
        let served = URL(string: "https://www.google.com/s2/favicons?domain=\(host)&sz=64")
    {
        sources.append(served)
    }
    return sources
}

/// An item's favicon, shown bare: the icon as the site serves it, nothing
/// behind it. A file glyph when there is no URL or the image fails.
public struct Favicon: View {
    let url: String
    var storedFaviconURL: String?
    var size: CGFloat = 16

    public init(url: String, storedFaviconURL: String? = nil, size: CGFloat = 16) {
        self.url = url
        self.storedFaviconURL = storedFaviconURL
        self.size = size
    }

    public var body: some View {
        let sources = faviconURLs(stored: storedFaviconURL, url: url)
        if !sources.isEmpty {
            CachedImage(sources) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit()
                } else if case .failure = phase {
                    fallback
                } else {
                    Color.clear
                }
            }
            .frame(width: size, height: size)
            .clipShape(Theme.shape(3))
        } else {
            fallback
        }
    }

    private var fallback: some View {
        Icon(.fileFilled, size: size)
            .foregroundStyle(Theme.mutedForeground)
    }
}

/// Whether a link is YouTube's (a video, a channel, a short).
public func isYouTubeLink(_ url: URL) -> Bool {
    guard let host = url.host?.lowercased() else { return false }
    return host == "youtu.be" || host == "youtube.com" || host.hasSuffix(".youtube.com")
}

/// A video's thumbnails, sharpest first. `maxresdefault` is missing for some
/// videos and `hqdefault` is 4:3 with black bars, so the 16:9 sizes come
/// before it. Empty when the link is not a video.
public func youtubeThumbnailURLs(_ url: String) -> [URL] {
    guard let id = youtubeVideoID(url) else { return [] }
    return ["maxresdefault", "hq720", "sddefault", "mqdefault"].compactMap {
        URL(string: "https://i.ytimg.com/vi/\(id)/\($0).jpg")
    }
}

/// The id of a YouTube video URL, or nil.
func youtubeVideoID(_ url: String) -> String? {
    guard let parsed = URL(string: url), var host = parsed.host?.lowercased() else { return nil }
    if host.hasPrefix("www.") { host.removeFirst(4) }
    let isID = { (candidate: Substring) in
        candidate.count == 11 && candidate.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
    }
    var path = Substring(parsed.path)
    while path.hasSuffix("/") { path = path.dropLast() }
    if host == "youtu.be" {
        let id = path.dropFirst().split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
        return isID(id) ? String(id) : nil
    }
    guard host == "youtube.com" || host == "m.youtube.com", path == "/watch" else { return nil }
    let id = URLComponents(url: parsed, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "v" }?.value
    return id.flatMap { isID(Substring($0)) ? $0 : nil }
}

/// The preview thumbnail for the roomiest row density: a YouTube video's
/// thumbnail, a stored preview image, or else the site's favicon on a quiet
/// tile. A drawn page with the title on it repeated the title beside it and
/// glared white in dark mode. No border and no badge: the domain is already
/// under the title.
public struct ItemThumbnail: View {
    let url: String
    let title: String
    var previewImageURL: URL?
    var width: CGFloat = 96
    var height: CGFloat = 54

    public init(url: String, title: String, previewImageURL: URL? = nil, width: CGFloat = 96, height: CGFloat = 54) {
        self.url = url
        self.title = title
        self.previewImageURL = previewImageURL
        self.width = width
        self.height = height
    }

    private var imageURL: URL? {
        if let id = youtubeVideoID(url) { return URL(string: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg") }
        return previewImageURL
    }

    public var body: some View {
        ZStack {
            Theme.fg(0.05)
            if let imageURL {
                CachedImage([imageURL]) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { favicon }
                }
            } else {
                favicon
            }
        }
        .frame(width: width, height: height)
        .clipShape(Theme.shape(4))
        .accessibilityHidden(true)
    }

    private var favicon: some View {
        Favicon(url: url, size: min(width, height) * 0.4)
    }
}
