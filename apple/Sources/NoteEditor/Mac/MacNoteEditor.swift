#if os(macOS)
    import AppKit
    import SwiftUI

    struct MacNoteEditor: NSViewRepresentable {
        @Binding var text: String
        let placeholder: String
        let onUploadImage: ((Data, String) async throws -> String)?
        let script: EditorScript?
        var reveal: EditorReveal?
        var contentInset: CGFloat = 24
        var header: AnyView?
        var onScroll: ((CGFloat) -> Void)?
        var cardAnchor: NoteCardAnchor?
        var onEscape: (() -> Void)?
        var itemLinks: NoteItemLinks?

        func makeNSView(context: Context) -> NSScrollView {
            let textView = NoteTextView.make()
            textView.placeholder = placeholder
            textView.minimumSideInset = contentInset
            let scroll = NSScrollView()
            scroll.drawsBackground = false
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = true
            if let header {
                let document = MacEditorDocument(textView: textView, header: header)
                scroll.documentView = document
                document.onLayout = { [weak cardAnchor] in cardAnchor?.documentDidLayout() }
                // The document follows the visible width; the clip view reports scrolling.
                scroll.contentView.postsFrameChangedNotifications = true
                scroll.contentView.postsBoundsChangedNotifications = true
                context.coordinator.observe(scroll, document: document)
            } else {
                scroll.documentView = textView
            }
            cardAnchor?.textView = textView
            textView.onEscape = onEscape
            context.coordinator.onScroll = onScroll
            textView.engine.onTextChange = { newText in
                if newText != context.coordinator.text.wrappedValue { context.coordinator.text.wrappedValue = newText }
            }
            textView.engine.onUploadImage = onUploadImage
            textView.engine.itemLinks = itemLinks
            textView.engine.load(text)
            if let script {
                // The window does not exist yet; focus and run once it does.
                DispatchQueue.main.async {
                    textView.window?.makeFirstResponder(textView)
                    textView.engine.run(script)
                }
            }
            if let reveal {
                context.coordinator.revealed = reveal.id
                DispatchQueue.main.async { textView.reveal(reveal.query) }
            }
            return scroll
        }

        func updateNSView(_ scroll: NSScrollView, context: Context) {
            let document = scroll.documentView as? MacEditorDocument
            guard let textView = document?.textView ?? scroll.documentView as? NoteTextView else { return }
            if let header { document?.setHeader(header) }
            context.coordinator.onScroll = onScroll
            context.coordinator.text = $text
            textView.onEscape = onEscape
            textView.engine.onUploadImage = onUploadImage
            textView.engine.itemLinks = itemLinks
            if textView.engine.savedText != text { textView.engine.load(text) }
            if let reveal, reveal.id != context.coordinator.revealed {
                context.coordinator.revealed = reveal.id
                textView.reveal(reveal.query)
            }
        }

        func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

        @MainActor
        final class Coordinator {
            var text: Binding<String>
            var revealed: UUID?
            var onScroll: ((CGFloat) -> Void)?
            private var observers: [NSObjectProtocol] = []
            init(text: Binding<String>) { self.text = text }

            func observe(_ scroll: NSScrollView, document: MacEditorDocument) {
                let clip = scroll.contentView
                observers.append(
                    NotificationCenter.default.addObserver(
                        forName: NSView.frameDidChangeNotification, object: clip, queue: .main
                    ) { [weak document] _ in MainActor.assumeIsolated { document?.relayout() } })
                observers.append(
                    NotificationCenter.default.addObserver(
                        forName: NSView.boundsDidChangeNotification, object: clip, queue: .main
                    ) { [weak self, weak clip, weak scroll] _ in
                        MainActor.assumeIsolated {
                            guard let clip, let scroll else { return }
                            // From the top of the notes, not of the window: under the title bar the
                            // scroll view's inset puts the first line below the bar.
                            self?.onScroll?(clip.bounds.origin.y + scroll.contentInsets.top)
                        }
                    })
                DispatchQueue.main.async {
                    document.relayout()
                    #if DEBUG
                        // `-scroll <points>` (a launch argument, so a default): open scrolled, for screenshots.
                        let points = UserDefaults.standard.double(forKey: "scroll")
                        if points > 0 {
                            scroll.contentView.scroll(to: NSPoint(x: 0, y: points - scroll.contentInsets.top))
                            scroll.reflectScrolledClipView(scroll.contentView)
                        }
                    #endif
                }
            }
        }
    }
#endif

#if os(macOS)
    import AppKit

    /// Gives the notes editor of a window the keyboard focus, so a menu
    /// command that acts on the editor (make card, bold) reaches it after
    /// the palette has had the focus.
    @MainActor
    public enum NoteEditorFocus {
        @discardableResult
        public static func focus(in window: NSWindow?) -> Bool {
            guard let window, let editor = find(in: window.contentView) else { return false }
            return window.makeFirstResponder(editor)
        }

        private static func find(in view: NSView?) -> NoteTextView? {
            guard let view else { return nil }
            if let editor = view as? NoteTextView { return editor }
            for subview in view.subviews {
                if let editor = find(in: subview) { return editor }
            }
            return nil
        }
    }
#endif
