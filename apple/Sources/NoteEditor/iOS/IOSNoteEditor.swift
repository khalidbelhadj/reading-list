#if os(iOS)
    import SwiftUI

    struct IOSNoteEditor: UIViewRepresentable {
        @Binding var text: String
        let placeholder: String
        let onUploadImage: ((Data, String) async throws -> String)?
        let script: EditorScript?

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
            return textView
        }

        func updateUIView(_ textView: NoteTextView, context: Context) {
            context.coordinator.text = $text
            textView.engine.onUploadImage = onUploadImage
            if textView.text != text { textView.engine.load(text) }
        }

        func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

        final class Coordinator {
            var text: Binding<String>
            init(text: Binding<String>) { self.text = text }
        }
    }
#endif
