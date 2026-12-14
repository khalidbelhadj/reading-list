import AppKit
import SwiftUI

/// Makes the window's title bar part of the page: transparent, no title, the
/// content running underneath. Without it the setup screen (which has no
/// toolbar) shows a system title bar with "Reading List" and a hairline.
private struct WindowChrome: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { Self.apply(to: view.window) }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { Self.apply(to: view.window) }
    }

    private static func apply(to window: NSWindow?) {
        guard let window else { return }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
        window.backgroundColor = .clear
        window.styleMask.insert(.fullSizeContentView)
    }
}

extension View {
    func transparentTitleBar() -> some View { background(WindowChrome()) }
}
