#if os(macOS)
    import AppKit
    import DesignKit
    import SwiftUI

    /// Draws the engine's menu under the characters that opened it, inside
    /// the text view so it scrolls with the note. Above them when there is no
    /// room below.
    @MainActor
    final class CaretMenuPresenter {
        private weak var textView: NoteTextView?
        private var hosting: NSHostingView<SuggestionMenu>?

        init(textView: NoteTextView) {
            self.textView = textView
        }

        func show(_ menu: CaretMenu?) {
            guard let textView, let menu else {
                hosting?.removeFromSuperview()
                hosting = nil
                return
            }
            let view = SuggestionMenu(
                rows: menu.rows, selection: menu.selected, wide: menu.isWide,
                onHover: { [weak textView] index in textView?.engine.selectMenuRow(index) },
                onPick: { [weak textView] index in
                    guard let textView else { return }
                    textView.window?.makeFirstResponder(textView)
                    textView.engine.pickMenuRow(index)
                })
            let host: NSHostingView<SuggestionMenu>
            if let hosting {
                host = hosting
                host.rootView = view
            } else {
                host = NSHostingView(rootView: view)
                textView.addSubview(host)
                hosting = host
            }
            host.frame = frame(at: menu.location, size: host.fittingSize, in: textView)
        }

        private func frame(at location: Int, size: NSSize, in textView: NoteTextView) -> NSRect {
            var actual = NSRange()
            let onScreen = textView.firstRect(
                forCharacterRange: NSRange(location: location, length: 1), actualRange: &actual)
            guard let window = textView.window else { return NSRect(origin: .zero, size: size) }
            let opener = textView.convert(window.convertFromScreen(onScreen), from: nil)
            let visible = textView.visibleRect
            let gap: CGFloat = 6
            // The rows' icons line up under the slash or the brackets.
            let x = min(max(opener.minX - 14, visible.minX + 8), visible.maxX - size.width - 8)
            var y = opener.maxY + gap
            if y + size.height > visible.maxY, opener.minY - gap - size.height >= visible.minY {
                y = opener.minY - gap - size.height
            }
            return NSRect(x: x, y: y, width: size.width, height: size.height)
        }
    }
#endif
