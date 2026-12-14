import Foundation

/// Thin scroll bars that show only while scrolling or hovering, whatever the
/// Mac's "Show scroll bars" setting and whether a mouse is attached. With a
/// mouse, Automatic gives the always-on legacy bars, which take a gutter and
/// a grey track out of every list. The app's own AppleShowScrollBars
/// preference outranks the global one; it is read as the app starts, so it
/// is set before any window opens.
enum OverlayScrollers {
    static func install() {
        UserDefaults.standard.set("WhenScrolling", forKey: "AppleShowScrollBars")
    }
}
