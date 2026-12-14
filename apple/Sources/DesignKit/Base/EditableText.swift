import SwiftUI

/// Text that edits in place. It renders as whatever text it sits in (a
/// title, a row label, a URL): same font, size and wrapping, and nothing
/// happens on hover or focus beyond the text cursor and the caret. Return
/// commits (single line), Escape reverts (Mac), blur commits.
public struct EditableText: View {
    @Binding var text: String
    var placeholder = ""
    var multiline = false
    var onCommit: (String) -> Void = { _ in }
    @State private var valueBeforeEdit = ""
    @FocusState private var focused: Bool

    public init(
        text: Binding<String>, placeholder: String = "", multiline: Bool = false,
        onCommit: @escaping (String) -> Void = { _ in }
    ) {
        _text = text
        self.placeholder = placeholder
        self.multiline = multiline
        self.onCommit = onCommit
    }

    public var body: some View {
        TextField(
            text: $text, prompt: Text(placeholder).foregroundStyle(Theme.mutedForeground),
            axis: multiline ? .vertical : .horizontal
        ) {
            Text(placeholder)
        }
        .textFieldStyle(.plain)
        .focusEffectDisabled()
        .focused($focused)
        .onChange(of: focused) { _, isFocused in
            if isFocused { valueBeforeEdit = text } else { onCommit(text) }
        }
        #if os(macOS)
            .onExitCommand {
                text = valueBeforeEdit
                focused = false
            }
        #endif
        .onSubmit { if !multiline { focused = false } }
    }
}
