#if os(iOS)
    import SwiftUI

    struct IOSNoteEditor: UIViewRepresentable {
        @Binding var text: String
        let placeholder: String
        let onUploadImage: ((Data, String) async throws -> String)?
        let script: EditorScript?
        var focusCardId: String?
        var editsFocusCard = false
        var focusToken = 0
        var header: AnyView?
        var onScroll: ((CGFloat) -> Void)?

        func makeUIView(context: Context) -> NoteTextView {
            let textView = NoteTextView.make()
            textView.placeholder = placeholder
            textView.engine.onTextChange = { newText in
                if newText != context.coordinator.text.wrappedValue { context.coordinator.text.wrappedValue = newText }
            }
            textView.engine.onUploadImage = onUploadImage
            textView.engine.load(text)
            if let header {
                let host = UIHostingController(rootView: Self.pinnedToTop(header))
                // The header moves under the status bar as it scrolls; it must not pad itself for it.
                host.safeAreaRegions = []
                host.view.backgroundColor = .clear
                context.coordinator.header = host
                textView.headerView = host.view
            }
            textView.onScroll = onScroll
            if let script {
                DispatchQueue.main.async {
                    textView.becomeFirstResponder()
                    textView.engine.run(script)
                }
            }
            context.coordinator.focusToken = focusToken
            if focusToken > 0 { focusAtEnd(textView) }
            if let focusCardId {
                // Layout settles (restyling changes line heights) before the card's position is known;
                // the sheet is still on its way up.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    textView.showCard(id: focusCardId, editing: editsFocusCard)
                }
            }
            return textView
        }

        func updateUIView(_ textView: NoteTextView, context: Context) {
            context.coordinator.text = $text
            textView.engine.onUploadImage = onUploadImage
            if textView.text != text { textView.engine.load(text) }
            if let header, let host = context.coordinator.header {
                host.rootView = Self.pinnedToTop(header)
                textView.headerChanged()
            }
            textView.onScroll = onScroll
            if focusToken != context.coordinator.focusToken {
                context.coordinator.focusToken = focusToken
                if focusToken > 0 { focusAtEnd(textView) }
            }
        }

        /// The view is sized to the header's final height at once, while the header animates
        /// toward it (the link preview opening); hosting centres its content, which moved the
        /// whole header up or down partway through. At the top, it stays put. The text view
        /// measures it with no height to spare, so the frame takes the header's own height.
        private static func pinnedToTop(_ header: AnyView) -> AnyView {
            AnyView(header.fixedSize(horizontal: false, vertical: true).frame(maxHeight: .infinity, alignment: .top))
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
            var header: UIHostingController<AnyView>?
            init(text: Binding<String>) { self.text = text }
        }
    }
#endif
