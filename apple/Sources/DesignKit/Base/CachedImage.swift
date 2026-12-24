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
/// It takes the first of its sources that can be drawn, and with none it keeps
/// trying while it is on screen.
public struct CachedImage<Content: View>: View {
    public typealias Phase = CachedImagePhase

    let sources: [URL]
    @ViewBuilder let content: (Phase) -> Content
    @State private var phase: Phase

    public init(_ sources: [URL], @ViewBuilder content: @escaping (Phase) -> Content) {
        self.sources = sources
        self.content = content
        _phase = State(
            initialValue: sources.lazy.compactMap(ImageStore.inMemory).first.map { .success(Image(platformImage: $0)) }
                ?? .empty)
    }

    public var body: some View {
        content(phase)
            .task(id: sources) { await load() }
    }

    private func load() async {
        let stored = await ImageStore.stored(firstOf: sources)
        // Also when there is none: the sources may have changed under an image already drawn.
        phase = stored.map { .success(Image(platformImage: $0)) } ?? .empty
        while !Task.isCancelled {
            if let fresh = await ImageStore.refreshed(firstOf: sources) {
                phase = .success(Image(platformImage: fresh))
            } else if phase.image == nil, let stored = await ImageStore.stored(firstOf: sources) {
                // Another row fetched it while this one waited.
                phase = .success(Image(platformImage: stored))
            }
            if phase.image != nil { return }
            phase = .failure
            guard let due = sources.map(ImageStore.nextFetch).min() else { return }
            try? await Task.sleep(for: .seconds(max(1, due.timeIntervalSinceNow)))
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
