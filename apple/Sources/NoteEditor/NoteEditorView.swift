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
    private let editsFocusCard: Bool
    private let focusToken: Int
    private let header: AnyView?
    private let onScroll: ((CGFloat) -> Void)?
    private let cardAnchor: NoteCardAnchor?
    private let onEscape: (() -> Void)?

    /// The widest the text column grows; wider windows centre it.
    public static let readingWidth = EditorScale.maxColumnWidth

    /// `onUploadImage` takes image data and its MIME type and returns the url
    /// to link to; without it, pasted images are ignored. `reveal` scrolls to
    /// a search match (Mac). `focusToken` above zero puts the caret at the end of the notes when it appears or changes (iPhone). `focusCardId` scrolls to that card's block when
    /// the editor appears and flashes it, or with `editsFocusCard` puts the caret in its question (iPhone). `header` scrolls with the
    /// notes above their first line, and `onScroll` reports how far they have
    /// scrolled. `cardAnchor` finds and places a card's block, and `onEscape`
    /// is Escape pressed in the notes with nothing of theirs to close (Mac).
    public init(
        text: Binding<String>, placeholder: String = "Write notes…",
        onUploadImage: ((Data, String) async throws -> String)? = nil, reveal: EditorReveal? = nil,
        contentInset: CGFloat = 24, focusCardId: String? = nil, editsFocusCard: Bool = false, focusToken: Int = 0,
        header: AnyView? = nil, onScroll: ((CGFloat) -> Void)? = nil, cardAnchor: NoteCardAnchor? = nil,
        onEscape: (() -> Void)? = nil
    ) {
        self.init(
            text: text, placeholder: placeholder, onUploadImage: onUploadImage, script: nil, reveal: reveal,
            contentInset: contentInset, focusCardId: focusCardId, editsFocusCard: editsFocusCard,
            focusToken: focusToken,
            header: header, onScroll: onScroll, cardAnchor: cardAnchor, onEscape: onEscape)
    }

    init(
        text: Binding<String>, placeholder: String, onUploadImage: ((Data, String) async throws -> String)?,
        script: EditorScript?, reveal: EditorReveal? = nil, contentInset: CGFloat = 24, focusCardId: String? = nil,
        editsFocusCard: Bool = false, focusToken: Int = 0, header: AnyView? = nil, onScroll: ((CGFloat) -> Void)? = nil,
        cardAnchor: NoteCardAnchor? = nil, onEscape: (() -> Void)? = nil
    ) {
        _text = text
        self.placeholder = placeholder
        self.onUploadImage = onUploadImage
        self.script = script
        self.reveal = reveal
        self.contentInset = contentInset
        self.focusCardId = focusCardId
        self.editsFocusCard = editsFocusCard
        self.focusToken = focusToken
        self.header = header
        self.onScroll = onScroll
        self.cardAnchor = cardAnchor
        self.onEscape = onEscape
    }

    public var body: some View {
        #if os(macOS)
            MacNoteEditor(
                text: $text, placeholder: placeholder, onUploadImage: onUploadImage, script: script, reveal: reveal,
                contentInset: contentInset, header: header, onScroll: onScroll, cardAnchor: cardAnchor,
                onEscape: onEscape)
        #else
            IOSNoteEditor(
                text: $text, placeholder: placeholder, onUploadImage: onUploadImage, script: script,
                focusCardId: focusCardId, editsFocusCard: editsFocusCard, focusToken: focusToken, header: header,
                onScroll: onScroll)
        #endif
    }
}
