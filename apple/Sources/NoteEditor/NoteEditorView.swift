import SwiftUI

/// The notes editor: markdown text, styled as you type. Cards, lists,
/// links and formatting work on the markdown itself, so what is stored is
/// exactly what the web app and MCP read.
public struct NoteEditorView: View {
    @Binding private var text: String
    private let placeholder: String
    private let onUploadImage: ((Data, String) async throws -> String)?
    private let script: EditorScript?

    /// `onUploadImage` takes image data and its MIME type and returns the url
    /// to link to; without it, pasted images are ignored.
    public init(
        text: Binding<String>, placeholder: String = "Write notes…",
        onUploadImage: ((Data, String) async throws -> String)? = nil
    ) {
        self.init(text: text, placeholder: placeholder, onUploadImage: onUploadImage, script: nil)
    }

    init(
        text: Binding<String>, placeholder: String, onUploadImage: ((Data, String) async throws -> String)?,
        script: EditorScript?
    ) {
        _text = text
        self.placeholder = placeholder
        self.onUploadImage = onUploadImage
        self.script = script
    }

    public var body: some View {
        #if os(macOS)
            MacNoteEditor(text: $text, placeholder: placeholder, onUploadImage: onUploadImage, script: script)
        #else
            IOSNoteEditor(text: $text, placeholder: placeholder, onUploadImage: onUploadImage, script: script)
        #endif
    }
}
