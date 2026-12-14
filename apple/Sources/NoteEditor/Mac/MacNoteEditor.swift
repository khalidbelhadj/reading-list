#if os(macOS)
    import AppKit
    import SwiftUI

    struct MacNoteEditor: NSViewRepresentable {
        @Binding var text: String
        let placeholder: String
        let onUploadImage: ((Data, String) async throws -> String)?
        let script: EditorScript?

        func makeNSView(context: Context) -> NSScrollView {
            let textView = NoteTextView.make()
            textView.placeholder = placeholder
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
            return scroll
        }

        func updateNSView(_ scroll: NSScrollView, context: Context) {
            guard let textView = scroll.documentView as? NoteTextView else { return }
            context.coordinator.text = $text
            textView.engine.onUploadImage = onUploadImage
            if textView.string != text { textView.engine.load(text) }
        }

        func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

        final class Coordinator {
            var text: Binding<String>
            init(text: Binding<String>) { self.text = text }
        }
    }
#endif
