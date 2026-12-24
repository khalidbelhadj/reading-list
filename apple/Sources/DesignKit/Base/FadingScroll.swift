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
    /// False lets content that fits be drawn past the edges, while it moves.
    var clips: Bool
    @ViewBuilder let content: () -> Content
    @State private var edges = Edges()

    public init(fade: CGFloat = 22, clips: Bool = true, @ViewBuilder content: @escaping () -> Content) {
        self.fade = fade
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
            let overflow = geometry.contentSize.height - geometry.containerSize.height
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
                    colors: [.black, edges.bottom ? .clear : .black], startPoint: .top, endPoint: .bottom
                )
                .frame(height: fade)
            }
            .padding(isClipped ? 0 : -4000)
        )
        .animation(Theme.stateMotion, value: edges)
    }
}
