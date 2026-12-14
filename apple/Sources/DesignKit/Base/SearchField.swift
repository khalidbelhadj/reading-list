import SwiftUI

/// A search field: magnifier, text, a clear button once there is text. On
/// iPhone it is a 48pt glass capsule (it sits in the bottom bar between the
/// round buttons); on the Mac a quiet 28pt field in the Input register.
public struct SearchField: View {
    @Binding var text: String
    var placeholder = "Search"
    var onSubmit: () -> Void = {}
    /// Changes to ask the field to take focus (the Find command).
    var focusToken = 0
    @FocusState private var focused: Bool

    public init(
        text: Binding<String>, placeholder: String = "Search", focusToken: Int = 0, onSubmit: @escaping () -> Void = {}
    ) {
        self.focusToken = focusToken
        _text = text
        self.placeholder = placeholder
        self.onSubmit = onSubmit
    }

    public var body: some View {
        HStack(spacing: 8) {
            Icon(.search, size: Theme.isPhone ? 18 : 14)
                .foregroundStyle(Theme.mutedForeground)
            TextField(text: $text, prompt: Text(placeholder).foregroundStyle(Theme.mutedForeground)) {
                Text(placeholder)
            }
            .textFieldStyle(.plain)
            .textStyle(.body)
            .foregroundStyle(Theme.foreground)
            .focusEffectDisabled()
            .focused($focused)
            .onSubmit(onSubmit)
            .onChange(of: focusToken) { focused = true }
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Icon(.x, size: Theme.isPhone ? 16 : 12)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.mutedForeground)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, Theme.isPhone ? 16 : 10)
        .frame(height: Theme.isPhone ? Theme.roundButtonSize : 28)
        .modifier(SearchFieldBackground())
    }
}

private struct SearchFieldBackground: ViewModifier {
    func body(content: Content) -> some View {
        if Theme.isPhone {
            content.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            content.background(Theme.fg(0.05), in: Theme.controlShape)
        }
    }
}
