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

        func makeNSView(context: Context) -> NSScrollView {
            let textView = NoteTextView.make()
            textView.placeholder = placeholder
            textView.minimumSideInset = contentInset
            let scroll = NSScrollView()
            scroll.drawsBackground = false
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = true
            scroll.documentView = textView
            textView.engine.onTextChange = { newText in
                if newText != context.coordinator.text.wrappedValue { context.coordinator.text.wrappedValue = newText }
            }
            textView.engine.onUploadImage = onUploadImage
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
            guard let textView = scroll.documentView as? NoteTextView else { return }
            context.coordinator.text = $text
            textView.engine.onUploadImage = onUploadImage
            if textView.string != text { textView.engine.load(text) }
            if let reveal, reveal.id != context.coordinator.revealed {
                context.coordinator.revealed = reveal.id
                textView.reveal(reveal.query)
            }
        }

        func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

        final class Coordinator {
            var text: Binding<String>
            var revealed: UUID?
            init(text: Binding<String>) { self.text = text }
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
