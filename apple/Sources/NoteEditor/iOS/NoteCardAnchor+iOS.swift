#if os(iOS)
    import UIKit

    extension NoteCardAnchor {
        /// The top of the card's block. Nil when the notes have no such card, or are not on screen yet.
        public func top(of cardId: String) -> CGFloat? {
            guard let textView, textView.window != nil, let block = textView.blockFrame(ofCard: cardId)
            else { return nil }
            return textView.convert(block, to: nil).minY
        }

        /// The same, but nil when the block has been scrolled out of sight.
        public func visibleTop(of cardId: String) -> CGFloat? {
            guard let textView, let block = textView.blockFrame(ofCard: cardId), textView.bounds.intersects(block)
            else { return nil }
            return top(of: cardId)
        }

        /// Scrolls the block's top to `top` and holds it there. Returns where it
        /// landed: a card near either end of the notes cannot scroll all the way.
        public func place(_ cardId: String, at top: CGFloat) -> CGFloat? {
            guard let textView, textView.window != nil, textView.bounds.height > 0, !isPlacing else { return nil }
            isPlacing = true
            defer { isPlacing = false }
            held = (cardId, top)
            textView.layoutIfNeeded()
            // Laid out in full by `top(of:)`, the notes know their real height only after another pass.
            guard self.top(of: cardId) != nil else { return nil }
            textView.layoutIfNeeded()
            guard let current = self.top(of: cardId) else { return nil }
            let lowest = -textView.adjustedContentInset.top
            let highest = max(
                lowest, textView.contentSize.height + textView.adjustedContentInset.bottom - textView.bounds.height)
            let offset = min(max(textView.contentOffset.y + current - top, lowest), highest)
            if abs(offset - textView.contentOffset.y) > 0.1 { textView.contentOffset.y = offset }
            return self.top(of: cardId)
        }

        /// The notes were laid out again: a held card goes back to its place.
        func notesDidLayout() {
            guard let held, !isPlacing else { return }
            _ = place(held.cardId, at: held.top)
        }

        /// Puts the caret at the end of the card's question, and the keyboard up.
        public func edit(_ cardId: String) {
            guard let textView, let end = textView.engine.questionEnd(ofCard: cardId) else { return }
            textView.becomeFirstResponder()
            textView.selectedRange = NSRange(location: end, length: 0)
        }

        /// Puts the keyboard away.
        public func endEditing() { textView?.resignFirstResponder() }
    }
#endif
