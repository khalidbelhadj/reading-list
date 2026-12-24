import DesignKit
import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// One card's block in an open notes editor: where it is in the window, and
/// scrolling it to a given height. The review uses it to open the notes
/// around the card without the card moving. Heights are measured down from
/// the window's top, as SwiftUI's global space is. The iPhone's half is in
/// `NoteCardAnchor+iOS`.
@MainActor
public final class NoteCardAnchor {
    weak var textView: NoteTextView?
    /// Kept in place until released: the header above the notes can still
    /// change height (an open link preview) in the first moments.
    var held: (cardId: String, top: CGFloat)?
    /// Scrolling lays the notes out again, which must not place the card again.
    var isPlacing = false

    /// How far above a review card the block's top goes for the two questions to coincide: the
    /// "Front" row (32) and the first line's leading, less the review card's padding.
    public static let questionDrop: CGFloat = 32 + TextStyle.note.leading - Flashcard.reviewPadding.height

    public init() {}

    #if os(macOS)
        /// The top of the card's block. Nil when the notes have no such card, or are not on screen yet.
        public func top(of cardId: String) -> CGFloat? {
            guard let textView, let content = textView.window?.contentView,
                let block = textView.blockFrame(ofCard: cardId)
            else { return nil }
            return content.bounds.height - textView.convert(block, to: nil).maxY
        }

        /// The same, but nil when the block has been scrolled out of sight.
        public func visibleTop(of cardId: String) -> CGFloat? {
            guard let textView, let block = textView.blockFrame(ofCard: cardId),
                textView.visibleRect.intersects(block)
            else { return nil }
            return top(of: cardId)
        }

        /// Scrolls the block's top to `top` and holds it there. Returns where it
        /// landed: a card near either end of the notes cannot scroll all the way.
        public func place(_ cardId: String, at top: CGFloat) -> CGFloat? {
            guard let textView, let scroll = textView.enclosingScrollView, scroll.contentView.bounds.height > 0
            else { return nil }
            held = nil
            (scroll.documentView as? MacEditorDocument)?.relayout()
            guard let current = self.top(of: cardId) else { return nil }
            held = (cardId, top)
            scroll.additionalSafeAreaInsets.bottom = Self.floatingRoom
            let clip = scroll.contentView
            let lowest = -scroll.contentInsets.top
            let highest = max(lowest, (scroll.documentView?.frame.height ?? 0) + Self.floatingRoom - clip.bounds.height)
            let offset = min(max(clip.bounds.origin.y + current - top, lowest), highest)
            clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: offset))
            scroll.reflectScrolledClipView(clip)
            return self.top(of: cardId)
        }

        /// Room under the last line, so it can be scrolled clear of what floats over the notes.
        private static let floatingRoom: CGFloat = 72

        /// How far above the window's bottom the notes end.
        public var spaceBelowNotes: CGFloat {
            guard let scroll = textView?.enclosingScrollView else { return 0 }
            return max(0, scroll.convert(scroll.bounds, to: nil).minY)
        }

        /// The page was laid out again: a held card goes back to its place.
        func documentDidLayout() {
            guard let held else { return }
            _ = place(held.cardId, at: held.top)
        }

        /// Puts the caret at the end of the card's question.
        public func edit(_ cardId: String) {
            guard let textView, let end = textView.engine.questionEnd(ofCard: cardId) else { return }
            textView.window?.makeFirstResponder(textView)
            textView.setSelectedRange(NSRange(location: end, length: 0))
        }
    #endif

    /// The block's size, as its surface is drawn.
    public func size(of cardId: String) -> CGSize? {
        guard let textView, let block = textView.blockFrame(ofCard: cardId) else { return nil }
        let container: NSTextContainer? = textView.textContainer
        return CGSize(width: container?.size.width ?? block.width, height: block.height)
    }

    /// Lets the notes scroll freely again.
    public func release() { held = nil }
}

extension NoteTextView {
    /// The surface drawn behind a card, in the text view's coordinates.
    func blockFrame(ofCard id: String) -> CGRect? {
        guard let range = engine.cardRange(id: id), let manager = textLayoutManager,
            let content = manager.textContentManager,
            let start = content.location(content.documentRange.location, offsetBy: range.location),
            let end = content.location(start, offsetBy: range.length),
            let textRange = NSTextRange(location: start, end: end)
        else { return nil }
        // From the top: what is only estimated above the card would put it in the wrong place.
        manager.ensureLayout(for: manager.documentRange)
        var frame = CGRect.null
        manager.enumerateTextLayoutFragments(from: start, options: []) { fragment in
            guard fragment.rangeInElement.location.compare(textRange.endLocation) == .orderedAscending
            else { return false }
            frame = frame.union(fragment.layoutFragmentFrame)
            return true
        }
        guard !frame.isNull else { return nil }
        #if os(macOS)
            return frame.offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y)
        #else
            return frame.offsetBy(dx: textContainerInset.left, dy: textContainerInset.top)
        #endif
    }
}
