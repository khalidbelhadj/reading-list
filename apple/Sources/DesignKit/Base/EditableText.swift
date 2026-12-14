import SwiftUI

/// Text that edits in place. It renders as whatever text it sits in (a
/// title, a row label, a URL): same font, size and wrapping, and nothing
/// happens on hover or focus beyond the text cursor and the caret. Return
/// commits (single line), Escape reverts (Mac), blur commits.
public struct EditableText: View {
    @Binding var text: String
    var placeholder = ""
    var multiline = false
    /// Takes the keyboard when it appears.
    var autofocus = false
    /// Return: for a wrapping title, hands the caret on instead of adding a line.
    var onReturn: (() -> Void)?
    var onCommit: (String) -> Void = { _ in }
    @State private var valueBeforeEdit = ""
    @FocusState private var focused: Bool

    public init(
        text: Binding<String>, placeholder: String = "", multiline: Bool = false, autofocus: Bool = false,
        onReturn: (() -> Void)? = nil, onCommit: @escaping (String) -> Void = { _ in }
    ) {
        _text = text
        self.placeholder = placeholder
        self.multiline = multiline
        self.autofocus = autofocus
        self.onReturn = onReturn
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
        .onSubmit { returned() }
        .onChange(of: text) { _, value in
            // A multi-line field may insert the newline itself; treat it as Return.
            if multiline, onReturn != nil, value.contains("\n") {
                text = value.replacingOccurrences(of: "\n", with: "")
                returned()
            }
        }
        .task {
            guard autofocus else { return }
            // After the screen has settled, so the keyboard rises with the view.
            try? await Task.sleep(for: .milliseconds(400))
            focused = true
        }
    }

    private func returned() {
        if let onReturn {
            focused = false
            onReturn()
        } else if !multiline {
            focused = false
        }
    }
}
