#if os(macOS)
    import AppKit
    import SwiftUI
    import Testing

    @testable import NoteEditor

    @MainActor
    struct MacEditorDocumentTests {
        /// The page must reach the end of the last card before anything has been scrolled into view:
        /// TextKit 2 only estimates the height of text it has not laid out.
        @Test func pageReachesTheEndOfTheLastCard() throws {
            let sentence = "A long line of notes that wraps over several lines in the column. "
            let prose = String(repeating: sentence, count: 8)
            let card = "```card\nWhy divide by the real share?\n---\n\(prose)\n```"
            let notes = (0..<40).map { "## Part \($0)\n\n\(prose)\n\n\(card)" }.joined(separator: "\n\n")

            let textView = NoteTextView.make()
            let document = MacEditorDocument(textView: textView, header: AnyView(Color.clear.frame(height: 100)))
            let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 900, height: 700))
            scroll.documentView = document
            textView.engine.load(notes)
            document.relayout()

            let manager = try #require(textView.textLayoutManager)
            let measured = textView.frame.height
            manager.ensureLayout(for: manager.documentRange)
            var bottom: CGFloat = 0
            manager.enumerateTextLayoutFragments(from: manager.documentRange.location, options: [.ensuresLayout]) {
                bottom = max(bottom, $0.layoutFragmentFrame.maxY)
                return true
            }
            let needed = bottom + textView.textContainerInset.height * 2
            #expect(abs(measured - needed) < 1, "page \(measured), text needs \(needed)")
        }
    }
#endif
