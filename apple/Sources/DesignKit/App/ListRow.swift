import SwiftUI

extension View {
    /// The web's `fade-r`: a long single line fades out at its right edge
    /// instead of ending in an ellipsis.
    public func fadeRight() -> some View {
        lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            .mask(
                HStack(spacing: 0) {
                    Rectangle()
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 24)
                }
            )
    }
}

/// One row of a list: leading icon or favicon, title, optional meta on the
/// right. A long title fades out at its right edge rather than ending in an
/// ellipsis. `selected` is the keyboard cursor or open item; `muted` fades
/// the whole row. 26pt on the Mac, a 56pt touch row on iPhone.
public struct ListRow<Leading: View, Trailing: View>: View {
    let title: String
    var meta: String?
    var selected = false
    var muted = false
    var height: CGFloat = Theme.listRowHeight
    var action: (() -> Void)?
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing
    @State private var hovering = false

    public init(
        title: String, meta: String? = nil, selected: Bool = false, muted: Bool = false,
        height: CGFloat = Theme.listRowHeight, action: (() -> Void)? = nil,
        @ViewBuilder leading: @escaping () -> Leading, @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.meta = meta
        self.selected = selected
        self.muted = muted
        self.height = height
        self.action = action
        self.leading = leading
        self.trailing = trailing
    }

    public var body: some View {
        HStack(spacing: Theme.isPhone ? 12 : 8) {
            leading()
                .frame(width: Theme.isPhone ? 28 : 14, height: Theme.isPhone ? 28 : 14)
            Text(title)
                .textStyle(.body)
                .foregroundStyle(muted ? Theme.mutedForeground : Theme.foreground)
                .fadeRight()
            if let meta {
                Text(meta)
                    .textStyle(.small)
                    .monospacedDigit()
                    .foregroundStyle(Theme.mutedForeground)
                    .fixedSize()
            }
            trailing()
        }
        .environment(\.iconSize, Theme.isPhone ? 24 : 14)
        .foregroundStyle(Theme.foreground)
        .padding(.horizontal, Theme.isPhone ? 12 : 8)
        .frame(height: height)
        .background(selected ? Theme.fg(0.07) : hovering ? Theme.fg(0.05) : .clear, in: Theme.controlShape)
        .contentShape(Theme.controlShape)
        .onHover { hovering = $0 }
        .onTapGesture { action?() }
    }
}

extension ListRow where Leading == EmptyView, Trailing == EmptyView {
    public init(
        title: String, meta: String? = nil, selected: Bool = false, muted: Bool = false,
        height: CGFloat = Theme.listRowHeight, action: (() -> Void)? = nil
    ) {
        self.init(
            title: title, meta: meta, selected: selected, muted: muted, height: height, action: action,
            leading: { EmptyView() }, trailing: { EmptyView() })
    }
}

extension ListRow where Trailing == EmptyView {
    public init(
        title: String, meta: String? = nil, selected: Bool = false, muted: Bool = false,
        height: CGFloat = Theme.listRowHeight, action: (() -> Void)? = nil,
        @ViewBuilder leading: @escaping () -> Leading
    ) {
        self.init(
            title: title, meta: meta, selected: selected, muted: muted, height: height, action: action,
            leading: leading, trailing: { EmptyView() })
    }
}
