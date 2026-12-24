import SwiftUI

/// A button with a menu that opens inside its window. On the Mac SwiftUI's
/// `Menu` always hangs below its button from the leading edge, so one near the
/// window's bottom or right edge lands outside. The menu itself is still the
/// system's, and may go outside when the window has no room for it.
public struct WindowMenu<Content: View, Label: View>: View {
    private let content: () -> Content
    private let label: () -> Label
    #if os(macOS)
        @State private var anchor = MenuAnchorView()
    #endif

    public init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder label: @escaping () -> Label) {
        self.content = content
        self.label = label
    }

    public var body: some View {
        #if os(macOS)
            Button(action: open, label: label).background(MenuAnchor(view: anchor))
        #else
            Menu(content: content, label: label)
        #endif
    }

    #if os(macOS)
        private func open() { anchor.open(NSHostingMenu(rootView: content())) }
    #endif
}

#if os(macOS)
    import AppKit

    /// Where a menu goes, in screen coordinates (y runs upward).
    enum MenuPlacement {
        /// Between the button and the menu.
        static let gap: CGFloat = 6
        /// Kept clear of the window's edges.
        static let margin: CGFloat = 8

        /// The menu's top left corner: under the button, or over it when only
        /// that fits, and slid sideways to stay within the window.
        static func topLeft(of menu: CGSize, from button: CGRect, in window: CGRect) -> CGPoint {
            let inside = window.insetBy(dx: margin, dy: margin)
            let left = max(inside.minX, min(button.minX, inside.maxX - menu.width))
            let below = button.minY - gap
            let above = button.maxY + gap + menu.height
            let opensAbove = below - menu.height < inside.minY && above <= inside.maxY
            return CGPoint(x: left, y: opensAbove ? above : below)
        }
    }

    /// The button's place in the window, for the menu to open from.
    final class MenuAnchorView: NSView {
        /// Kept while its chosen item does its work.
        private var openMenu: NSMenu?

        func open(_ menu: NSMenu) {
            guard let window else { return }
            openMenu = menu
            menu.appearance = effectiveAppearance
            menu.update()
            let button = window.convertToScreen(convert(bounds, to: nil))
            let frame = ConfirmAnchorView.host(of: window).frame
            menu.popUp(
                positioning: nil, at: MenuPlacement.topLeft(of: menu.size, from: button, in: frame), in: nil)
        }
    }

    private struct MenuAnchor: NSViewRepresentable {
        let view: MenuAnchorView

        func makeNSView(context: Context) -> MenuAnchorView { view }
        func updateNSView(_ view: MenuAnchorView, context: Context) {}
    }
#endif
