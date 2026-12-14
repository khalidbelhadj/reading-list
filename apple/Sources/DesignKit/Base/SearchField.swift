import SwiftUI

/// A search field: magnifier, text, a clear button once there is text. A glass
/// capsule: 48pt on iPhone between the bottom bar's round buttons, 28pt at
/// the top of the Mac sidebar.
public struct SearchField: View {
    @Binding var text: String
    var placeholder = "Search"
    var onSubmit: () -> Void = {}
    /// Changes to ask the field to take focus (the Find command).
    var focusToken = 0
    var focusesOnAppear = false
    var onFocusLost: () -> Void = {}
    var onFocusChange: (Bool) -> Void = { _ in }
    @FocusState private var focused: Bool

    public init(
        text: Binding<String>, placeholder: String = "Search", focusToken: Int = 0, focusesOnAppear: Bool = false,
        onSubmit: @escaping () -> Void = {}, onFocusLost: @escaping () -> Void = {},
        onFocusChange: @escaping (Bool) -> Void = { _ in }
    ) {
        self.onFocusChange = onFocusChange
        self.focusToken = focusToken
        self.focusesOnAppear = focusesOnAppear
        self.onFocusLost = onFocusLost
        _text = text
        self.placeholder = placeholder
        self.onSubmit = onSubmit
    }

    public var body: some View {
        HStack(spacing: 8) {
            Icon(.search, size: Theme.isPhone ? 22 : 16)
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
            .onChange(of: focused) {
                onFocusChange(focused)
                if !focused { onFocusLost() }
            }
            .onAppear { if focusesOnAppear { focused = true } }
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Icon(.x, size: Theme.isPhone ? 20 : 12)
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
        content.glassEffect(.regular.interactive(), in: Capsule())
    }
}
