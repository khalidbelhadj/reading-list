import SwiftUI

/// A titled group of settings rows with hairlines between them and an
/// optional footnote. On iPhone the group is a quiet card; on the Mac it is
/// flat: the rows sit on the window, divided by hairlines inset to the text.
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
            // A filled group, as System Settings draws one: set apart by fill, no border.
            #if os(iOS)
                .background(Theme.card, in: Theme.controlShape)
            #else
                .padding(.vertical, 2)
                .background(Theme.fg(0.045), in: Theme.surfaceShape)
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
