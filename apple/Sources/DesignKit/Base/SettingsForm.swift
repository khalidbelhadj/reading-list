import SwiftUI

/// A titled group of settings rows with hairlines between them and an
/// optional footnote. On iPhone the group is a quiet card; on the Mac it is
/// a bordered pane with a soft sheen (`settingsSurface`), its rows divided by
/// hairlines inset to the text.
public struct SettingsSection<Content: View>: View {
    var title: String?
    var footer: String?
    @ViewBuilder let content: () -> Content

    public init(_ title: String? = nil, footer: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content
    }

    #if os(macOS)
        private let inset: CGFloat = 12
        private let hairlineTrailing: CGFloat = 12
    #else
        private let inset: CGFloat = 4
        private let hairlineTrailing: CGFloat = 0
    #endif

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.horizontal, inset)
            }
            Group(subviews: content()) { subviews in
                VStack(spacing: 0) {
                    ForEach(subviews.indices, id: \.self) { index in
                        if index > 0 {
                            Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, 12).padding(
                                .trailing, hairlineTrailing)
                        }
                        subviews[index]
                    }
                }
            }
            #if os(iOS)
                .background(Theme.card, in: Theme.controlShape)
            #else
                .padding(.vertical, 2)
                .settingsSurface()
            #endif
            if let footer {
                Text(footer)
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.horizontal, inset)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Theme {
    /// The sheen across the top of a settings group, fading out by the bottom.
    static let settingsSheen = dynamic(oklch(1, 0, 0, alpha: 0.55), oklch(0.96, 0.003, 80, alpha: 0.05))
    /// A settings group's border: brighter along the top, as light catches an edge.
    static let settingsEdgeTop = dynamic(oklch(0.22, 0.004, 70, alpha: 0.07), oklch(0.96, 0.003, 80, alpha: 0.16))
    static let settingsEdge = dynamic(oklch(0.22, 0.004, 70, alpha: 0.12), oklch(0.96, 0.003, 80, alpha: 0.07))
}

extension View {
    /// A settings group's surface: a quiet fill lit from above and a hairline
    /// border, so the group reads as a pane of glass rather than a flat patch.
    /// No shadow: it sits on the window, it does not float.
    public func settingsSurface() -> some View {
        self
            .background {
                ZStack {
                    Theme.surfaceShape.fill(Theme.fg(0.04))
                    Theme.surfaceShape.fill(
                        LinearGradient(colors: [Theme.settingsSheen, .clear], startPoint: .top, endPoint: .bottom))
                }
            }
            .overlay {
                Theme.surfaceShape.strokeBorder(
                    LinearGradient(
                        colors: [Theme.settingsEdgeTop, Theme.settingsEdge], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1)
            }
    }
}

/// One settings row: title (and a hint beneath) on the left, the control on
/// the right: a switch, a select, a segmented control, a button.
public struct SettingsRow<Control: View>: View {
    let title: String
    var hint: String?
    @ViewBuilder let control: () -> Control

    public init(_ title: String, hint: String? = nil, @ViewBuilder control: @escaping () -> Control) {
        self.title = title
        self.hint = hint
        self.control = control
    }

    public var body: some View {
        Field(title, hint: hint, orientation: .horizontal, content: control)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(minHeight: Theme.isPhone ? 52 : 36)
    }
}
