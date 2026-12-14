import SwiftUI

/// A menu item's label with a Tabler icon. Menus take an image, so the icon
/// goes in as a template image rendered from the SVG.
public struct MenuLabel: View {
    let title: String
    let icon: TablerIcon
    /// Painted in the destructive colour (Delete); pair with `role: .destructive`.
    var destructive = false
    /// Paints the icon alone (the star gold on Star / Unstar).
    var iconTint: Color?
    @Environment(\.colorScheme) private var scheme

    public init(_ title: String, _ icon: TablerIcon, destructive: Bool = false, iconTint: Color? = nil) {
        self.title = title
        self.icon = icon
        self.destructive = destructive
        self.iconTint = iconTint
    }

    public var body: some View {
        Label {
            // AppKit menus take an attributed title's colour where a
            // foreground style would be dropped.
            Text(destructive ? coloured(title, Theme.destructive) : AttributedString(title))
        } icon: {
            IconStore.menuImage(icon, tint: tint, tintName: destructive ? "destructive" : "tint", scheme: scheme)
        }
        // macOS 27.2 shows a menu label's icon only when asked to.
        .labelStyle(.titleAndIcon)
    }

    private var tint: Color? { destructive ? Theme.destructive : iconTint }

    private func coloured(_ text: String, _ color: Color) -> AttributedString {
        var attributed = AttributedString(text)
        attributed.foregroundColor = color
        return attributed
    }
}

// Menus are the system's: a dropdown from a trigger, or a context menu on
// right-click or long press, both on Liquid Glass. Items take a leading icon
// and show their shortcut on the right; destructive last.
