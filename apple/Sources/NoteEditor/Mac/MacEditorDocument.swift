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
        /// The header is drawn at the top of a view taller than it ever gets, which lies under the
        /// notes: one sized to it would be too short for a frame as the link preview opens, and
        /// hosting centres what doesn't fit, so the title sank and rose again.
        private static let headerCanvasHeight: CGFloat = 4000
        /// The header's height as SwiftUI last laid it out; nil until it first reports one.
        private var headerHeight: CGFloat?

        init(textView: NoteTextView, header: AnyView) {
            self.textView = textView
            self.header = NSHostingController(rootView: AnyView(EmptyView()))
            self.header.sizingOptions = []
            super.init(frame: .zero)
            setHeader(header)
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

        /// The header reports its height once laid out. Measuring it here instead read a stale one:
        /// views inside that observe the model themselves have not updated yet.
        func setHeader(_ rootView: AnyView) {
            header.rootView = AnyView(
                rootView
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.size.height
                    } action: { [weak self] height in
                        guard let self else { return }
                        // Whole points: a view's origin is rounded, so a fraction never compares equal.
                        headerHeight = height.rounded(.up)
                        relayout(animated: !inLiveResize)
                    }
                    .frame(maxHeight: .infinity, alignment: .top))
        }

        /// The header animates its own height change (the link preview opening); the notes
        /// under it follow over the same time instead of jumping to where they end up.
        private static let headerMotion: TimeInterval = 0.42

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
        func relayout(animated: Bool = false) {
            guard let clip = enclosingScrollView?.contentView else { return }
            let width = clip.bounds.width
            let headerHeight =
                headerHeight ?? header.sizeThatFits(in: CGSize(width: width, height: 0)).height
            let canvas = NSRect(x: 0, y: 0, width: width, height: Self.headerCanvasHeight)
            if header.view.frame != canvas { header.view.frame = canvas }
            if textView.frame.width != width {
                textView.setFrameSize(NSSize(width: width, height: textView.frame.height))
            }
            let textHeight = max(measuredTextHeight(), clip.bounds.height - headerHeight)
            if textView.frame.height != textHeight {
                textView.setFrameSize(NSSize(width: width, height: textHeight))
            }
            if textView.frame.origin.y != headerHeight {
                let origin = NSPoint(x: 0, y: headerHeight)
                // Only once on screen and placed: the first layout puts the notes straight where they go.
                if animated, window != nil, textView.frame.origin.y > 0 {
                    NSAnimationContext.runAnimationGroup { context in
                        context.duration = Self.headerMotion
                        context.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 0.9, 0.3, 1)
                        textView.animator().setFrameOrigin(origin)
                    }
                } else {
                    textView.setFrameOrigin(origin)
                }
            }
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
