import SwiftUI

#if os(macOS)
    import AppKit
    typealias PlatformImage = NSImage
#else
    import UIKit
    typealias PlatformImage = UIImage
#endif

/// A remote image kept in memory and on disk (`ImageStore`). AsyncImage
/// keeps nothing: in a lazy list every row that scrolls back into view fetched
/// and decoded its favicon or preview again and drew empty meanwhile, which
/// made scrolling hitch and flicker, and every launch began blank. Here the
/// stored copy draws at once and a newer one replaces it when there is one.
public struct CachedImage<Content: View>: View {
    public typealias Phase = CachedImagePhase

    let url: URL
    @ViewBuilder let content: (Phase) -> Content
    @State private var phase: Phase

    public init(url: URL, @ViewBuilder content: @escaping (Phase) -> Content) {
        self.url = url
        self.content = content
        _phase = State(initialValue: ImageStore.inMemory(url).map { .success(Image(platformImage: $0)) } ?? .empty)
    }

    public var body: some View {
        content(phase)
            .task(id: url) {
                if phase.image == nil, let stored = await ImageStore.stored(url) {
                    phase = .success(Image(platformImage: stored))
                }
                if let fresh = await ImageStore.refreshed(url) {
                    phase = .success(Image(platformImage: fresh))
                } else if phase.image == nil {
                    phase = .failure
                }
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

extension Image {
    fileprivate init(platformImage: PlatformImage) {
        #if os(macOS)
            self.init(nsImage: platformImage)
        #else
            self.init(uiImage: platformImage)
        #endif
    }
}
