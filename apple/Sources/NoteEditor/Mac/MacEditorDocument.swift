#if os(macOS)
    import AppKit
    import SwiftUI

    /// The scroll view's document when the notes have a header (the item's
    /// title and link): the header on top, the text view under it, both
    /// scrolling together. It sizes itself to the header plus the text, and
    /// never shorter than the visible area so a click below the text still
    /// lands in the notes.
    final class MacEditorDocument: NSView {
        let textView: NoteTextView
        private let header: NSHostingController<AnyView>

        init(textView: NoteTextView, header: AnyView) {
            self.textView = textView
            self.header = NSHostingController(rootView: header)
            self.header.sizingOptions = []
            super.init(frame: .zero)
            addSubview(self.header.view)
            addSubview(textView)
            // The document sizes the text view itself: TextKit 2 only sizes it to
            // what it has laid out, which stops the page short of the last line.
            textView.autoresizingMask = []
            textView.isVerticallyResizable = false
            // Not resizable, the text view would cap its container at its own height.
            textView.textContainer?.heightTracksTextView = false
            textView.textContainer?.size.height = .greatestFiniteMagnitude
            // Typing, loading and restyling (which changes line heights) all edit the storage.
            NotificationCenter.default.addObserver(
                self, selector: #selector(storageChanged), name: NSTextStorage.didProcessEditingNotification,
                object: textView.textStorage)
            // A user's edit, posted before the text view scrolls to the caret: grow the page first.
            NotificationCenter.default.addObserver(
                self, selector: #selector(userEdited), name: NSText.didChangeNotification, object: textView)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override var isFlipped: Bool { true }

        func setHeader(_ rootView: AnyView) {
            header.rootView = rootView
            relayout()
        }

        private var isRelayoutScheduled = false

        @objc private func userEdited() { relayout() }

        /// Layout is not allowed mid-edit, so measure once the edit is over, once per run of the loop.
        @objc private func storageChanged() {
            guard !isRelayoutScheduled else { return }
            isRelayoutScheduled = true
            DispatchQueue.main.async { [weak self] in
                self?.isRelayoutScheduled = false
                self?.relayout()
            }
        }

        /// Called when the visible width changes, the header changes or the text grows.
        func relayout() {
            guard let clip = enclosingScrollView?.contentView else { return }
            let width = clip.bounds.width
            let headerHeight = header.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
            header.view.frame = NSRect(x: 0, y: 0, width: width, height: headerHeight)
            if textView.frame.width != width {
                textView.setFrameSize(NSSize(width: width, height: textView.frame.height))
            }
            let textHeight = max(measuredTextHeight(), clip.bounds.height - headerHeight)
            if textView.frame.height != textHeight {
                textView.setFrameSize(NSSize(width: width, height: textHeight))
            }
            if textView.frame.origin.y != headerHeight { textView.setFrameOrigin(NSPoint(x: 0, y: headerHeight)) }
            let size = NSSize(width: width, height: headerHeight + textView.frame.height)
            if frame.size != size { setFrameSize(size) }
        }

        /// The bottom of the last line, laying it out if needed.
        private func measuredTextHeight() -> CGFloat {
            guard let manager = textView.textLayoutManager else { return textView.frame.height }
            var bottom: CGFloat = 0
            manager.enumerateTextLayoutFragments(
                from: manager.documentRange.endLocation, options: [.reverse, .ensuresLayout]
            ) { fragment in
                bottom = fragment.layoutFragmentFrame.maxY
                return false
            }
            return bottom + textView.textContainerInset.height * 2
        }
    }
#endif
