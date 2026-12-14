#if os(iOS)
    import SwiftUI

    struct IOSNoteEditor: UIViewRepresentable {
        @Binding var text: String
        let placeholder: String
        let onUploadImage: ((Data, String) async throws -> String)?
        let script: EditorScript?
        var focusCardId: String?
        var focusToken = 0

        func makeUIView(context: Context) -> NoteTextView {
            let textView = NoteTextView.make()
            textView.placeholder = placeholder
            textView.engine.onTextChange = { newText in
                if newText != context.coordinator.text.wrappedValue { context.coordinator.text.wrappedValue = newText }
            }
            textView.engine.onUploadImage = onUploadImage
            textView.engine.load(text)
            if let script {
                DispatchQueue.main.async {
                    textView.becomeFirstResponder()
                    textView.engine.run(script)
                }
            }
            context.coordinator.focusToken = focusToken
            if focusToken > 0 { focusAtEnd(textView) }
            if let focusCardId {
                // Layout settles (restyling changes line heights) before the card's position is known.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { textView.showCard(id: focusCardId) }
            }
            return textView
        }

        func updateUIView(_ textView: NoteTextView, context: Context) {
            context.coordinator.text = $text
            textView.engine.onUploadImage = onUploadImage
            if textView.text != text { textView.engine.load(text) }
            if focusToken != context.coordinator.focusToken {
                context.coordinator.focusToken = focusToken
                if focusToken > 0 { focusAtEnd(textView) }
            }
        }

        /// After the screen has settled, so the keyboard rises with the view rather than before it.
        private func focusAtEnd(_ textView: NoteTextView) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                textView.becomeFirstResponder()
                textView.selectedRange = NSRange(location: (textView.text as NSString).length, length: 0)
            }
        }

        func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

        final class Coordinator {
            var text: Binding<String>
            var focusToken = 0
            init(text: Binding<String>) { self.text = text }
        }
    }
#endif
