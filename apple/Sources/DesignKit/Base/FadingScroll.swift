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
    @ViewBuilder let content: () -> Content
    @State private var edges = Edges()

    public init(fade: CGFloat = 22, @ViewBuilder content: @escaping () -> Content) {
        self.fade = fade
        self.content = content
    }

    public var body: some View {
        ScrollView {
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(!edges.overflows)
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
        )
        .animation(Theme.stateMotion, value: edges)
    }
}
