#if os(iOS)
    import DesignKit
    import UIKit

    extension NoteTextView {
        /// Scrolls so the card's block sits in the upper part of the view and
        /// flashes a soft wash over it that fades out, or with `editing` puts
        /// the caret at the end of its question.
        func showCard(id: String, editing: Bool = false) {
            guard let range = engine.cardRange(id: id), let manager = textLayoutManager,
                let content = manager.textContentManager,
                let start = content.location(content.documentRange.location, offsetBy: range.location),
                let end = content.location(start, offsetBy: range.length),
                let textRange = NSTextRange(location: start, end: end)
            else { return }
            // From the top: what is only estimated above the card would put it in the wrong place.
            manager.ensureLayout(for: manager.documentRange)
            layoutIfNeeded()
            var frame = CGRect.null
            manager.enumerateTextSegments(in: textRange, type: .standard, options: []) { _, segment, _, _ in
                frame = frame.union(segment)
                return true
            }
            guard !frame.isNull else { return }
            let column = CGRect(
                x: textContainerInset.left - 6, y: frame.minY + textContainerInset.top - 4,
                width: bounds.width - textContainerInset.left - textContainerInset.right + 12, height: frame.height + 8)
            let maxOffset = max(
                -adjustedContentInset.top, contentSize.height - bounds.height + adjustedContentInset.bottom)
            let target = min(max(column.minY - 96, -adjustedContentInset.top), maxOffset)
            // At once: an animated scroll stops short when the text's height is corrected on the way.
            contentOffset = CGPoint(x: 0, y: target)
            if editing, let end = engine.questionEnd(ofCard: id) {
                becomeFirstResponder()
                selectedRange = NSRange(location: end, length: 0)
                return
            }
            let wash = UIView(frame: column)
            wash.isUserInteractionEnabled = false
            wash.backgroundColor = EditorColors.accent.withAlphaComponent(0.16)
            wash.layer.cornerRadius = Theme.radiusControl + 2
            wash.layer.cornerCurve = .continuous
            wash.alpha = 0
            addSubview(wash)
            UIView.animate(withDuration: 0.25, delay: 0.25, options: .curveEaseOut) {
                wash.alpha = 1
            } completion: { _ in
                UIView.animate(withDuration: 0.9, delay: 0.5, options: .curveEaseIn) {
                    wash.alpha = 0
                } completion: { _ in
                    wash.removeFromSuperview()
                }
            }
        }
    }
#endif
