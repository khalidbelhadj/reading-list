#if os(iOS)
    import DesignKit
    import SwiftUI
    import UIKit

    /// Draws the engine's slash menu under the slash that opened it, inside
    /// the text view so it scrolls with the note. Above the slash when the
    /// keyboard leaves no room below.
    @MainActor
    final class SlashMenuPresenter {
        private weak var textView: NoteTextView?
        private var hosting: UIHostingController<SuggestionMenu>?

        /// The menu while it shows, so the text view's own taps leave it alone.
        var view: UIView? { hosting?.view }

        init(textView: NoteTextView) {
            self.textView = textView
        }

        func show(_ menu: SlashMenu?) {
            guard let textView, let menu else {
                hosting?.view.removeFromSuperview()
                hosting = nil
                return
            }
            let view = SuggestionMenu(
                rows: menu.items.map(SlashMenuRows.row), selection: menu.selected,
                onPick: { [weak textView] index in textView?.engine.pickSlashItem(index) })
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
            let size = host.sizeThatFits(in: CGSize(width: SuggestionMenu.width, height: .greatestFiniteMagnitude))
            host.view.frame = frame(for: menu.range, size: size, in: textView)
        }

        private func frame(for range: NSRange, size: CGSize, in textView: NoteTextView) -> CGRect {
            guard let start = textView.position(from: textView.beginningOfDocument, offset: range.location) else {
                return CGRect(origin: .zero, size: size)
            }
            let slash = textView.caretRect(for: start)
            let visible = CGRect(origin: textView.contentOffset, size: textView.bounds.size)
            let gap: CGFloat = 8
            // The rows' icons line up under the slash.
            let x = min(max(slash.minX - 14, visible.minX + 12), visible.maxX - size.width - 12)
            var y = slash.maxY + gap
            if y + size.height > visible.maxY, slash.minY - gap - size.height >= visible.minY {
                y = slash.minY - gap - size.height
            }
            return CGRect(x: x, y: y, width: size.width, height: size.height)
        }
    }
#endif
