import SwiftUI

/// Scrolling content that fades out softly at an edge only while there is
/// more beyond it. It does not scroll (and so does not steal drags from a
/// parent gesture) until its content is taller than the space it has.
public struct FadingScroll<Content: View>: View {
    private struct Edges: Equatable {
        var top = false
        var bottom = false
        var overflows = false
    }

    var fade: CGFloat
    /// The height of a bar floating over the bottom edge: the content starts to
    /// fade above it and is gone by its middle, so nothing shows around or below it.
    var bottomBar: CGFloat
    /// False lets content that fits be drawn past the edges, while it moves.
    var clips: Bool
    @ViewBuilder let content: () -> Content
    @State private var edges = Edges()

    public init(
        fade: CGFloat = 22, bottomBar: CGFloat = 0, clips: Bool = true,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.fade = fade
        self.bottomBar = bottomBar
        self.clips = clips
        self.content = content
    }

    private var isClipped: Bool { clips || edges.overflows }

    public var body: some View {
        ScrollView {
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(!edges.overflows)
        .scrollClipDisabled(!isClipped)
        .onScrollGeometryChange(for: Edges.self) { geometry in
            let offset = geometry.contentOffset.y + geometry.contentInsets.top
            // Margins count: content that would sit under a bar floating over it scrolls clear of it.
            let insets = geometry.contentInsets
            let overflow = geometry.contentSize.height + insets.top + insets.bottom - geometry.containerSize.height
            return Edges(top: offset > 1, bottom: offset < overflow - 1, overflows: overflow > 1)
        } action: { _, new in
            edges = new
        }
        .mask(
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [edges.top ? .clear : .black, .black], startPoint: .top, endPoint: .bottom
                )
                .frame(height: fade)
                Rectangle()
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(
                            color: edges.bottom ? .clear : .black,
                            location: (fade + bottomBar / 2) / (fade + bottomBar)),
                    ], startPoint: .top, endPoint: .bottom
                )
                .frame(height: fade + bottomBar)
            }
            .padding(isClipped ? 0 : -4000)
        )
        .animation(Theme.stateMotion, value: edges)
    }
}
