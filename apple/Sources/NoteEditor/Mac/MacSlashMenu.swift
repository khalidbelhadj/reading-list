#if os(macOS)
    import AppKit
    import DesignKit
    import SwiftUI

    /// Draws the engine's slash menu under the slash that opened it, inside
    /// the text view so it scrolls with the note. Above the slash when there
    /// is no room below.
    @MainActor
    final class SlashMenuPresenter {
        private weak var textView: NoteTextView?
        private var hosting: NSHostingView<SuggestionMenu>?

        init(textView: NoteTextView) {
            self.textView = textView
        }

        func show(_ menu: SlashMenu?) {
            guard let textView, let menu else {
                hosting?.removeFromSuperview()
                hosting = nil
                return
            }
            let view = SuggestionMenu(
                rows: menu.items.map(SlashMenuRows.row), selection: menu.selected,
                onHover: { [weak textView] index in textView?.engine.selectSlashItem(index) },
                onPick: { [weak textView] index in
                    guard let textView else { return }
                    textView.window?.makeFirstResponder(textView)
                    textView.engine.pickSlashItem(index)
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
            host.frame = frame(for: menu.range, size: host.fittingSize, in: textView)
        }

        private func frame(for range: NSRange, size: NSSize, in textView: NoteTextView) -> NSRect {
            var actual = NSRange()
            let onScreen = textView.firstRect(
                forCharacterRange: NSRange(location: range.location, length: 1), actualRange: &actual)
            guard let window = textView.window else { return NSRect(origin: .zero, size: size) }
            let slash = textView.convert(window.convertFromScreen(onScreen), from: nil)
            let visible = textView.visibleRect
            let gap: CGFloat = 6
            // The rows' icons line up under the slash.
            let x = min(max(slash.minX - 14, visible.minX + 8), visible.maxX - size.width - 8)
            var y = slash.maxY + gap
            if y + size.height > visible.maxY, slash.minY - gap - size.height >= visible.minY {
                y = slash.minY - gap - size.height
            }
            return NSRect(x: x, y: y, width: size.width, height: size.height)
        }
    }
#endif
