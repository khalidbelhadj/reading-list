import SwiftUI

/// Where an item's favicon comes from: the stored one when the extractor
/// found it, otherwise Google's favicon service for the item's host.
public func faviconURL(stored: String? = nil, url: String) -> URL? {
    if let stored, let storedURL = URL(string: stored) { return storedURL }
    guard let host = URL(string: url)?.host, !host.isEmpty else { return nil }
    return URL(string: "https://www.google.com/s2/favicons?domain=\(host)&sz=64")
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
        if let source = faviconURL(stored: storedFaviconURL, url: url) {
            CachedImage(url: source) { phase in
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

private let paperTitle = Theme.dynamic(oklch(0.21, 0.006, 285), oklch(0.21, 0.006, 285))
private let paperLine = Theme.dynamic(oklch(0.87, 0.006, 286), oklch(0.87, 0.006, 286))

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

/// The preview thumbnail for the roomiest row density: a YouTube thumbnail
/// when the URL is a video, otherwise a "page" peeking up from a tinted tray
/// (a stored first-page render, or a stylised title and lines), with a
/// favicon badge in the corner.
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

    public var body: some View {
        ZStack {
            Theme.fg(0.05)
            if let id = youtubeVideoID(url), let thumb = URL(string: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg") {
                CachedImage(url: thumb) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { page }
                }
            } else {
                page
            }
        }
        .frame(width: width, height: height)
        .clipShape(Theme.shape(3))
        .overlay(Theme.shape(3).strokeBorder(Theme.fg(0.05), lineWidth: 1))
        .overlay(alignment: .bottomTrailing) {
            Favicon(url: url, size: 12)
                .clipShape(Theme.shape(2))
                .frame(width: 16, height: 16)
                .background(Theme.background.opacity(0.9), in: Theme.shape(3))
                .overlay(Theme.shape(3).strokeBorder(Theme.fg(0.1), lineWidth: 1))
                .padding(4)
        }
    }

    /// The sheet of paper emerging from the tray.
    private var page: some View {
        GeometryReader { geometry in
            let sheet = UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3)
            ZStack(alignment: .topLeading) {
                sheet.fill(Theme.paper)
                    .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                if let previewImageURL {
                    CachedImage(url: previewImageURL) { phase in
                        if let image = phase.image { image.resizable().scaledToFill() } else { Color.clear }
                    }
                    .clipShape(sheet)
                } else {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title.trimmingCharacters(in: .whitespaces).isEmpty ? "Untitled" : title)
                            .font(Typography.sans(6, .semibold))
                            .foregroundStyle(paperTitle)
                            .lineLimit(2)
                        Capsule().fill(paperLine).frame(height: 2).padding(.top, 2)
                        Capsule().fill(paperLine).frame(width: geometry.size.width * 0.88 - 12, height: 2)
                        Capsule().fill(paperLine).frame(width: geometry.size.width * 0.7 - 12, height: 2)
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 6)
                }
            }
            .frame(width: geometry.size.width - 24, height: geometry.size.height * 1.3 - 8)
            .offset(x: 12, y: 8)
        }
    }
}
