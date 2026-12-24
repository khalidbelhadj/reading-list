import AppKit
import SwiftUI

/// Makes the window's title bar part of the page: transparent, no title, the
/// content running underneath. Without it the setup screen (which has no
/// toolbar) shows a system title bar with "Reading List" and a hairline.
private struct WindowChrome: NSViewRepresentable {
    /// With the sidebar closed, the page's title shows only if the window allows one.
    let showsTitle: Bool

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { apply(to: view.window) }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { apply(to: view.window) }
    }

    private func apply(to window: NSWindow?) {
        guard let window else { return }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = showsTitle ? .visible : .hidden
        window.titlebarSeparatorStyle = .none
        window.backgroundColor = .clear
        window.styleMask.insert(.fullSizeContentView)
    }
}

extension View {
    func transparentTitleBar(showsTitle: Bool = false) -> some View {
        background(WindowChrome(showsTitle: showsTitle))
    }
}
