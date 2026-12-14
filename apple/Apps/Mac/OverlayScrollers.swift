import AppKit

/// Thin scroll bars that show only while scrolling or hovering, whatever the
/// Mac's "Show scroll bars" setting and whether a mouse is attached. With a
/// mouse, Automatic gives the always-on legacy bars, which take a gutter
/// and a grey track out of every list. Every scroll view, SwiftUI's
/// included, asks NSScroller for its preferred style; this answers overlay.
enum OverlayScrollers {
    @MainActor static func install() {
        let selector = #selector(getter: NSScroller.preferredScrollerStyle)
        guard let method = class_getClassMethod(NSScroller.self, selector) else { return }
        let overlay: @convention(block) (AnyClass) -> Int = { _ in NSScroller.Style.overlay.rawValue }
        method_setImplementation(method, imp_implementationWithBlock(overlay))
    }
}
