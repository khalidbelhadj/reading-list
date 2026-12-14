import SwiftUI

/// The notes editor: markdown text, styled as you type. Cards, lists,
/// links and formatting work on the markdown itself, so what is stored is
/// exactly what the web app and MCP read.
public struct NoteEditorView: View {
    @Binding private var text: String
    private let placeholder: String
    private let onUploadImage: ((Data, String) async throws -> String)?
    private let script: EditorScript?
    private let reveal: EditorReveal?
    private let contentInset: CGFloat
    private let focusCardId: String?
    private let focusToken: Int
    private let header: AnyView?
    private let onScroll: ((CGFloat) -> Void)?

    /// The widest the text column grows; wider windows centre it.
    public static let readingWidth = EditorScale.maxColumnWidth

    /// `onUploadImage` takes image data and its MIME type and returns the url
    /// to link to; without it, pasted images are ignored. `reveal` scrolls to
    /// a search match (Mac). `focusToken` above zero puts the caret at the end of the notes when it appears or changes (iPhone). `focusCardId` scrolls to that card's block when
    /// the editor appears and flashes it (iPhone). `header` scrolls with the
    /// notes above their first line, and `onScroll` reports how far they have
    /// scrolled.
    public init(
        text: Binding<String>, placeholder: String = "Write notes…",
        onUploadImage: ((Data, String) async throws -> String)? = nil, reveal: EditorReveal? = nil,
        contentInset: CGFloat = 24, focusCardId: String? = nil, focusToken: Int = 0, header: AnyView? = nil,
        onScroll: ((CGFloat) -> Void)? = nil
    ) {
        self.init(
            text: text, placeholder: placeholder, onUploadImage: onUploadImage, script: nil, reveal: reveal,
            contentInset: contentInset, focusCardId: focusCardId, focusToken: focusToken, header: header,
            onScroll: onScroll)
    }

    init(
        text: Binding<String>, placeholder: String, onUploadImage: ((Data, String) async throws -> String)?,
        script: EditorScript?, reveal: EditorReveal? = nil, contentInset: CGFloat = 24, focusCardId: String? = nil,
        focusToken: Int = 0, header: AnyView? = nil, onScroll: ((CGFloat) -> Void)? = nil
    ) {
        _text = text
        self.placeholder = placeholder
        self.onUploadImage = onUploadImage
        self.script = script
        self.reveal = reveal
        self.contentInset = contentInset
        self.focusCardId = focusCardId
        self.focusToken = focusToken
        self.header = header
        self.onScroll = onScroll
    }

    public var body: some View {
        #if os(macOS)
            MacNoteEditor(
                text: $text, placeholder: placeholder, onUploadImage: onUploadImage, script: script, reveal: reveal,
                contentInset: contentInset, header: header, onScroll: onScroll)
        #else
            IOSNoteEditor(
                text: $text, placeholder: placeholder, onUploadImage: onUploadImage, script: script,
                focusCardId: focusCardId, focusToken: focusToken, header: header, onScroll: onScroll)
        #endif
    }
}
