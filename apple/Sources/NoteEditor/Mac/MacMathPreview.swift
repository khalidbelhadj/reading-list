#if os(macOS)
    import AppKit
    import DesignKit
    import SwiftUI

    /// Shows the live result of the inline formula being written, under its
    /// source and inside the text view so it scrolls with the note.
    @MainActor
    final class MathPreviewPresenter {
        private weak var textView: NoteTextView?
        private var hosting: NSHostingView<MathPreview>?
        private var range = NSRange(location: 0, length: 0)

        init(textView: NoteTextView) {
            self.textView = textView
        }

        func show(_ preview: InlineMathPreview?) {
            guard let textView, let preview else {
                hosting?.removeFromSuperview()
                hosting = nil
                return
            }
            let view = MathPreview(preview, maxWidth: min(textView.visibleRect.width - 32, EditorScale.maxColumnWidth))
            let host: NSHostingView<MathPreview>
            if let hosting {
                host = hosting
                host.rootView = view
            } else {
                host = PassthroughHostingView(rootView: view)
                textView.addSubview(host)
                hosting = host
            }
            range = preview.range
            place()
        }

        /// Puts the result by its source again, after the text or the window moved.
        func place() {
            guard let textView, let hosting else { return }
            let fitted = frame(for: range, size: hosting.fittingSize, in: textView)
            if hosting.frame != fitted { hosting.frame = fitted }
        }

        private func frame(for range: NSRange, size: NSSize, in textView: NoteTextView) -> NSRect {
            guard let window = textView.window, range.length > 0 else { return NSRect(origin: .zero, size: size) }
            func rect(_ location: Int) -> NSRect {
                var actual = NSRange()
                let onScreen = textView.firstRect(
                    forCharacterRange: NSRange(location: location, length: 1), actualRange: &actual)
                return textView.convert(window.convertFromScreen(onScreen), from: nil)
            }
            let first = rect(range.location)
            let last = rect(NSMaxRange(range) - 1)
            // Of the scroll view: a short note's text view ends right under its last line.
            let clip = textView.enclosingScrollView?.contentView
            let visible = clip.map { textView.convert($0.bounds, from: $0) } ?? textView.visibleRect
            let gap: CGFloat = 4
            // The result lines up with its source, and goes above it when there is no room below.
            let x = max(
                visible.minX + 8, min(first.minX - MathPreview.padding, visible.maxX - size.width - 8))
            var y = last.maxY + gap
            if y + size.height > visible.maxY, first.minY - gap - size.height >= visible.minY {
                y = first.minY - gap - size.height
            }
            return NSRect(x: x.rounded(), y: y.rounded(), width: size.width, height: size.height)
        }
    }

    /// The result is only looked at: clicks go to the text under it.
    private final class PassthroughHostingView: NSHostingView<MathPreview> {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
#endif
