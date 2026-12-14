import SwiftUI

/// A titled group of settings rows on a quiet card, with hairlines between
/// the rows and an optional footnote. Looks right in a macOS Settings tab
/// and in an iPhone sheet: the card takes the width it is given.
public struct SettingsSection<Content: View>: View {
    var title: String?
    var footer: String?
    @ViewBuilder let content: () -> Content

    public init(_ title: String? = nil, footer: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.horizontal, 4)
            }
            Group(subviews: content()) { subviews in
                VStack(spacing: 0) {
                    ForEach(subviews.indices, id: \.self) { index in
                        if index > 0 {
                            Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, 12)
                        }
                        subviews[index]
                    }
                }
            }
            .background(Theme.card, in: Theme.controlShape)
            .overlay(Theme.controlShape.strokeBorder(Theme.hairline, lineWidth: 1))
            if let footer {
                Text(footer)
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.horizontal, 4)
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
            .padding(.vertical, Theme.isPhone ? 6 : 4)
            .frame(minHeight: Theme.isPhone ? 52 : 36)
    }
}
