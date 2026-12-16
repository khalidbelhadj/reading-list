import CryptoKit
import DesignKit
import Foundation
import SwiftUI
import WebKit
import os

#if os(macOS)
    import AppKit
    typealias SnapshotImage = NSImage
#else
    import UIKit
    typealias SnapshotImage = UIImage
#endif

/// Still pictures of web pages, for the link preview under an item's title.
/// A page is loaded once in an offscreen web view at a desktop window's
/// size and photographed (a YouTube video uses its thumbnail); the picture is kept on disk, so it is there at
/// once the next time. A picture over an hour old is taken again in the
/// background and replaced only if that works. Owned by the app model.
@MainActor
@Observable
final class PageSnapshots {
    private(set) var phases: [String: LinkPreviewPhase] = [:]
    @ObservationIgnored private var jobs: [String: SnapshotJob] = [:]
    /// When each page was last photographed, or a retake last tried.
    @ObservationIgnored private var takenAt: [String: Date] = [:]
    private static let freshFor: TimeInterval = 60 * 60
    private static let log = Logger(subsystem: "ReadingList", category: "PageSnapshots")

    func phase(for url: String) -> LinkPreviewPhase { phases[url] ?? .loading }

    /// A YouTube row came into view: fetch its thumbnail now, so opening it
    /// slides in with the picture rather than an empty surface that fills in
    /// after. Only videos: a page picture needs a web view, too costly to
    /// make for rows that may never be opened.
    func prefetch(_ url: String) {
        guard phases[url] == nil, !youtubeThumbnailURLs(url).isEmpty else { return }
        load(url)
    }

    /// Shows the stored picture and takes a new one when there is none or
    /// it is over an hour old, unless one is being taken.
    func load(_ url: String) {
        guard jobs[url] == nil else { return }
        guard let pageURL = URL(string: url), ["http", "https"].contains(pageURL.scheme?.lowercased() ?? "") else {
            phases[url] = .failed
            return
        }
        if phases[url] == nil, let (image, date) = Self.stored(for: url) {
            phases[url] = .ready(Image(snapshot: image))
            takenAt[url] = date
        }
        if let taken = takenAt[url], Date.now.timeIntervalSince(taken) < Self.freshFor { return }
        takenAt[url] = .now
        if phases[url] == nil { phases[url] = .loading }
        // A video's own thumbnail says more than a picture of YouTube's page, and needs no web view.
        let thumbnails = youtubeThumbnailURLs(url)
        if !thumbnails.isEmpty {
            Task { [weak self] in
                let image = await Self.firstThumbnail(of: thumbnails)
                self?.finished(image, for: url)
            }
            return
        }
        Task { [weak self] in
            // Making the web view holds the main thread for a tenth of a second
            // or more. Opening an item never photographed played its slide in
            // a few frames; after the slide, the pause goes unseen.
            try? await Task.sleep(for: Self.startDelay)
            self?.photograph(pageURL, for: url)
        }
    }

    private static let startDelay = Duration.milliseconds(500)

    private func photograph(_ pageURL: URL, for url: String) {
        let job = SnapshotJob(url: pageURL) { [weak self] image in
            self?.jobs[url] = nil
            self?.finished(image, for: url)
        }
        jobs[url] = job
        job.start()
    }

    private func finished(_ image: SnapshotImage?, for url: String) {
        guard let image else {
            Self.log.info("No picture of \(url, privacy: .private)")
            // A picture already shown stays; only a page never photographed fails.
            if case .ready = phases[url] { return }
            phases[url] = .failed
            return
        }
        withAnimation(.easeOut(duration: 0.25)) { phases[url] = .ready(Image(snapshot: image)) }
        Self.store(image, for: url)
    }

    /// The first of a video's thumbnails YouTube has; a missing size answers 404.
    private static func firstThumbnail(of candidates: [URL]) async -> SnapshotImage? {
        for candidate in candidates {
            guard let (data, response) = try? await URLSession.shared.data(from: candidate),
                (response as? HTTPURLResponse)?.statusCode == 200, let image = SnapshotImage(data: data)
            else { continue }
            return image
        }
        return nil
    }

    // MARK: Disk

    private static var folder: URL {
        // The app's own folder: outside a sandbox the caches directory is the whole user's.
        URL.cachesDirectory
            .appending(path: Bundle.main.bundleIdentifier ?? "ReadingList", directoryHint: .isDirectory)
            .appending(path: "PageSnapshots", directoryHint: .isDirectory)
    }

    private static func file(for url: String) -> URL {
        // Thumbnails under their own name, so a picture of the page taken before never stands in.
        let key = youtubeThumbnailURLs(url).isEmpty ? url : "thumbnail " + url
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return folder.appending(path: "\(digest).jpg")
    }

    private static func stored(for url: String) -> (SnapshotImage, Date)? {
        let file = file(for: url)
        guard let data = try? Data(contentsOf: file), let image = SnapshotImage(data: data) else { return nil }
        let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        return (image, date ?? .distantPast)
    }

    private static func store(_ image: SnapshotImage, for url: String) {
        guard let data = image.jpegData else { return }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file(for: url), options: .atomic)
        } catch {
            log.error("Could not keep a page picture: \(error.localizedDescription)")
        }
    }
}

/// One page being photographed. Gives up after a while rather than waiting
/// on a page that never finishes.
@MainActor
private final class SnapshotJob: NSObject, WKNavigationDelegate {
    /// A laptop browser window: pages lay out as they do on a desktop.
    private static let viewport = CGSize(width: 1280, height: 800)
    private let url: URL
    private let completion: (SnapshotImage?) -> Void
    private let webView: WKWebView
    #if os(macOS)
        private var window: NSWindow?
    #endif
    private var finished = false

    init(url: URL, completion: @escaping (SnapshotImage?) -> Void) {
        self.url = url
        self.completion = completion
        let configuration = WKWebViewConfiguration()
        // No cookies or storage kept from one page to the next, or with anything else.
        configuration.websiteDataStore = .nonPersistent()
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        webView = WKWebView(frame: CGRect(origin: .zero, size: Self.viewport), configuration: configuration)
        super.init()
        webView.navigationDelegate = self
    }

    func start() {
        // The web view draws only inside a window; this one sits far off screen.
        #if os(macOS)
            let window = NSWindow(
                contentRect: NSRect(origin: NSPoint(x: -20_000, y: -20_000), size: Self.viewport),
                styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.isExcludedFromWindowsMenu = true
            window.ignoresMouseEvents = true
            window.contentView = webView
            window.orderBack(nil)
            self.window = window
        #else
            webView.frame.origin = CGPoint(x: -20_000, y: 0)
            webView.isUserInteractionEnabled = false
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            scenes.first?.keyWindow?.addSubview(webView)
        #endif
        webView.load(URLRequest(url: url))
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            self?.finish(nil)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Fonts, images and late layout land just after the load ends.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            self?.photograph()
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { finish(nil) }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error
    ) { finish(nil) }

    private func photograph() {
        guard !finished else { return }
        let configuration = WKSnapshotConfiguration()
        configuration.rect = CGRect(origin: .zero, size: Self.viewport)
        // Twice the widest the preview is drawn, for a sharp picture on a Retina screen.
        configuration.snapshotWidth = 1280
        webView.takeSnapshot(with: configuration) { [weak self] image, _ in
            self?.finish(image)
        }
    }

    private func finish(_ image: SnapshotImage?) {
        guard !finished else { return }
        finished = true
        webView.stopLoading()
        webView.navigationDelegate = nil
        #if os(macOS)
            window?.contentView = nil
            window?.close()
            window = nil
        #else
            webView.removeFromSuperview()
        #endif
        completion(image)
    }
}

extension Image {
    fileprivate init(snapshot: SnapshotImage) {
        #if os(macOS)
            self.init(nsImage: snapshot)
        #else
            self.init(uiImage: snapshot)
        #endif
    }
}

extension SnapshotImage {
    fileprivate var jpegData: Data? {
        #if os(macOS)
            guard let tiff = tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
            return bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.82])
        #else
            jpegData(compressionQuality: 0.82)
        #endif
    }
}
