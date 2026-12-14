import SwiftUI

#if os(macOS)
    import AppKit
#endif

/// What sits inside an Input on either side: an icon, a key cap, a short
/// label. Decorative, so the field itself stays the target.
public enum InputSlot {
    case icon(TablerIcon)
    case kbd(String)
    case text(String)

    @MainActor @ViewBuilder
    var view: some View {
        switch self {
        case .icon(let icon): Icon(icon, size: Theme.isPhone ? 18 : 14)
        case .kbd(let keys): Kbd(keys)
        case .text(let text): Text(text).textStyle(.small)
        }
    }
}

/// Text field. A quiet fill at rest and while focused (the caret is the
/// focus indicator, no ring). `leading` and `trailing` put an icon, a key
/// cap or a short label inside the field on either side. `glass` is for a
/// field that floats over content.
public struct Input: View {
    @Binding var text: String
    var placeholder = ""
    var leading: InputSlot?
    var trailing: InputSlot?
    var invalid = false
    var disabled = false
    var glass = false
    /// Take focus on appear.
    var autofocus = false
    /// With `autofocus`, select the whole value so typing replaces it.
    var selectAll = false
    var onSubmit: () -> Void = {}
    @State private var hovering = false
    @FocusState private var focused: Bool

    public init(
        text: Binding<String>, placeholder: String = "", leading: InputSlot? = nil, trailing: InputSlot? = nil,
        invalid: Bool = false, disabled: Bool = false, glass: Bool = false, autofocus: Bool = false,
        selectAll: Bool = false, onSubmit: @escaping () -> Void = {}
    ) {
        _text = text
        self.placeholder = placeholder
        self.leading = leading
        self.trailing = trailing
        self.invalid = invalid
        self.disabled = disabled
        self.glass = glass
        self.autofocus = autofocus
        self.selectAll = selectAll
        self.onSubmit = onSubmit
    }

    private var height: CGFloat { Theme.isPhone ? 44 : 28 }

    public var body: some View {
        HStack(spacing: 8) {
            if let leading {
                leading.view.foregroundStyle(Theme.mutedForeground)
            }
            TextField(text: $text, prompt: Text(placeholder).foregroundStyle(Theme.mutedForeground)) {
                Text(placeholder)
            }
            .textFieldStyle(.plain)
            .textStyle(.body)
            .foregroundStyle(Theme.foreground)
            .focusEffectDisabled()
            .focused($focused)
            .onSubmit(onSubmit)
            if let trailing {
                trailing.view.foregroundStyle(Theme.mutedForeground)
            }
        }
        .padding(.horizontal, Theme.isPhone ? 14 : 10)
        .frame(height: height)
        .background(glass ? Color.clear : Theme.fg(hovering ? 0.07 : 0.05), in: Theme.controlShape)
        .glassEffect(.regular, in: Theme.controlShape, when: glass)
        .overlay(invalid ? Theme.controlShape.strokeBorder(Theme.destructive.opacity(0.4), lineWidth: 2) : nil)
        .opacity(disabled ? 0.5 : 1)
        .disabled(disabled)
        .onHover { hovering = $0 }
        .onAppear {
            guard autofocus else { return }
            // The field is not in the window yet on appear; take focus a beat later.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(60))
                focused = true
                #if os(macOS)
                    if selectAll {
                        try? await Task.sleep(for: .milliseconds(30))
                        NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
                    }
                #endif
            }
        }
    }
}

/// Multi-line text. Same surface as Input; grows with `rows`, never with a
/// drag handle.
public struct Textarea: View {
    @Binding var text: String
    var placeholder = ""
    var rows = 3
    var disabled = false
    @State private var hovering = false

    public init(text: Binding<String>, placeholder: String = "", rows: Int = 3, disabled: Bool = false) {
        _text = text
        self.placeholder = placeholder
        self.rows = rows
        self.disabled = disabled
    }

    public var body: some View {
        TextEditor(text: $text)
            .textStyle(.body)
            .foregroundStyle(Theme.foreground)
            .scrollContentBackground(.hidden)
            .scrollDisabled(true)
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
            .frame(height: CGFloat(rows) * TextStyle.body.lineHeight + 16)
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .textStyle(.body)
                        .foregroundStyle(Theme.mutedForeground)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .allowsHitTesting(false)
                }
            }
            .background(Theme.fg(hovering ? 0.07 : 0.05), in: Theme.controlShape)
            .opacity(disabled ? 0.5 : 1)
            .disabled(disabled)
            .onHover { hovering = $0 }
    }
}
