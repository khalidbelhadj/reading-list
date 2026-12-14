import SwiftUI

#if os(macOS)
    import AppKit
    typealias PlatformImage = NSImage
#else
    import UIKit
    typealias PlatformImage = UIImage
#endif

/// A remote image kept decoded in memory once loaded. AsyncImage keeps
/// nothing: in a lazy list every row that scrolls back into view fetched and
/// decoded its favicon or preview again and drew empty meanwhile, which made
/// scrolling hitch and flicker. Here a row that has been seen draws at once.
public struct CachedImage<Content: View>: View {
    public typealias Phase = CachedImagePhase

    let url: URL
    @ViewBuilder let content: (Phase) -> Content
    @State private var phase: Phase

    public init(url: URL, @ViewBuilder content: @escaping (Phase) -> Content) {
        self.url = url
        self.content = content
        _phase = State(initialValue: ImageMemory.phase(for: url))
    }

    public var body: some View {
        content(phase)
            .task(id: url) {
                if case .success = phase { return }
                phase = await ImageMemory.load(url)
            }
    }
}

/// Where a `CachedImage` is: loading, drawn, or failed (the caller's fallback).
public enum CachedImagePhase {
    case empty
    case success(Image)
    case failure

    public var image: Image? {
        if case .success(let image) = self { return image }
        return nil
    }
}

/// The decoded images, shared by every `CachedImage`. A cache rather than
/// state: NSCache drops entries under memory pressure on its own.
@MainActor
private enum ImageMemory {
    private static let images = NSCache<NSURL, PlatformImage>()
    private static var failed: Set<URL> = []

    static func phase(for url: URL) -> CachedImagePhase {
        if let image = images.object(forKey: url as NSURL) { return .success(Image(platformImage: image)) }
        return failed.contains(url) ? .failure : .empty
    }

    static func load(_ url: URL) async -> CachedImagePhase {
        if let image = images.object(forKey: url as NSURL) { return .success(Image(platformImage: image)) }
        guard let (data, _) = try? await URLSession.shared.data(from: url), let image = PlatformImage(data: data)
        else {
            failed.insert(url)
            return .failure
        }
        images.setObject(image, forKey: url as NSURL)
        return .success(Image(platformImage: image))
    }
}

extension Image {
    fileprivate init(platformImage: PlatformImage) {
        #if os(macOS)
            self.init(nsImage: platformImage)
        #else
            self.init(uiImage: platformImage)
        #endif
    }
}
