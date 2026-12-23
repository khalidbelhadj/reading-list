#if os(iOS)
    import DesignKit
    import SwiftUI
    import UIKit

    /// Shows the live result of the inline formula being written, under its
    /// source and inside the text view so it scrolls with the note.
    @MainActor
    final class MathPreviewPresenter {
        private weak var textView: NoteTextView?
        private var hosting: UIHostingController<MathPreview>?

        init(textView: NoteTextView) {
            self.textView = textView
        }

        func show(_ preview: InlineMathPreview?) {
            guard let textView, let preview else {
                hosting?.view.removeFromSuperview()
                hosting = nil
                return
            }
            let maxWidth = textView.bounds.width - 32
            let view = MathPreview(preview, maxWidth: maxWidth)
            let host: UIHostingController<MathPreview>
            if let hosting {
                host = hosting
                host.rootView = view
            } else {
                host = UIHostingController(rootView: view)
                host.safeAreaRegions = []
                host.view.backgroundColor = .clear
                // Only looked at: taps go to the text under it.
                host.view.isUserInteractionEnabled = false
                textView.addSubview(host.view)
                hosting = host
            }
            let size = host.sizeThatFits(in: CGSize(width: maxWidth, height: .greatestFiniteMagnitude))
            host.view.frame = frame(for: preview.range, size: size, in: textView)
        }

        private func frame(for range: NSRange, size: CGSize, in textView: NoteTextView) -> CGRect {
            guard let start = textView.position(from: textView.beginningOfDocument, offset: range.location),
                let end = textView.position(from: start, offset: range.length)
            else { return CGRect(origin: .zero, size: size) }
            let first = textView.caretRect(for: start)
            let last = textView.caretRect(for: end)
            let gap: CGFloat = 8
            let x = max(16, min(first.minX - MathPreview.padding, textView.bounds.width - size.width - 16))
            return CGRect(x: x.rounded(), y: (last.maxY + gap).rounded(), width: size.width, height: size.height)
        }
    }
#endif
