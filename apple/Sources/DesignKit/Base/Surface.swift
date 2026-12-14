import SwiftUI

/// The two kinds of surface the system has: opaque (cards, popovers,
/// dialogs) and frost (sidebars, floating panels over content or wallpaper).
/// There is no third kind; if something needs one, the answer is a
/// different layout.
public struct Surface<Content: View>: View {
    public enum Kind: Sendable { case opaque, frost }
    public enum Padding: CGFloat, Sendable { case none = 0, sm = 12, md = 20, lg = 28 }

    var kind: Kind = .opaque
    var padding: Padding = .md
    @ViewBuilder let content: () -> Content

    public init(kind: Kind = .opaque, padding: Padding = .md, @ViewBuilder content: @escaping () -> Content) {
        self.kind = kind
        self.padding = padding
        self.content = content
    }

    public var body: some View {
        let inner = content()
            .padding(padding.rawValue)
            .foregroundStyle(Theme.foreground)
        switch kind {
        case .opaque:
            inner
                .background(Theme.card, in: Theme.surfaceShape)
                .surfaceEdge()
        case .frost:
            inner.frost()
        }
    }
}
