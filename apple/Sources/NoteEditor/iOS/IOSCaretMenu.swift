#if os(iOS)
    import DesignKit
    import SwiftUI
    import UIKit

    /// Draws the engine's menu under the characters that opened it, inside
    /// the text view so it scrolls with the note. Above them when the keyboard
    /// leaves no room below.
    @MainActor
    final class CaretMenuPresenter {
        private weak var textView: NoteTextView?
        private var hosting: UIHostingController<SuggestionMenu>?

        /// The menu while it shows, so the text view's own taps leave it alone.
        var view: UIView? { hosting?.view }

        init(textView: NoteTextView) {
            self.textView = textView
        }

        func show(_ menu: CaretMenu?) {
            guard let textView, let menu else {
                hosting?.view.removeFromSuperview()
                hosting = nil
                return
            }
            let view = SuggestionMenu(
                rows: menu.rows, selection: menu.selected, wide: menu.isWide,
                onPick: { [weak textView] index in textView?.engine.pickMenuRow(index) })
            let host: UIHostingController<SuggestionMenu>
            if let hosting {
                host = hosting
                host.rootView = view
            } else {
                host = UIHostingController(rootView: view)
                host.safeAreaRegions = []
                host.view.backgroundColor = .clear
                textView.addSubview(host.view)
                hosting = host
            }
            let width = SuggestionMenu.width(wide: menu.isWide)
            let size = host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
            host.view.frame = frame(at: menu.location, size: size, in: textView)
        }

        private func frame(at location: Int, size: CGSize, in textView: NoteTextView) -> CGRect {
            guard let start = textView.position(from: textView.beginningOfDocument, offset: location) else {
                return CGRect(origin: .zero, size: size)
            }
            let opener = textView.caretRect(for: start)
            let visible = CGRect(origin: textView.contentOffset, size: textView.bounds.size)
            let gap: CGFloat = 8
            // The rows' icons line up under the slash or the brackets.
            let x = min(max(opener.minX - 14, visible.minX + 12), visible.maxX - size.width - 12)
            var y = opener.maxY + gap
            if y + size.height > visible.maxY, opener.minY - gap - size.height >= visible.minY {
                y = opener.minY - gap - size.height
            }
            return CGRect(x: x, y: y, width: size.width, height: size.height)
        }
    }
#endif
