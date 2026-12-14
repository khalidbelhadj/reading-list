import SwiftUI

public struct SelectItem<Value: Hashable>: Identifiable {
    public let value: Value
    public let label: String
    public var id: Value { value }

    public init(value: Value, label: String) {
        self.value = value
        self.label = label
    }
}

/// One-of-many in a popup. The trigger looks like an Input; the popup is the
/// system's glass menu, dropped beneath it.
public struct Select<Value: Hashable>: View {
    @Binding var selection: Value?
    let items: [SelectItem<Value>]
    var placeholder = "Choose"
    var disabled = false
    @State private var hovering = false

    public init(
        selection: Binding<Value?>, items: [SelectItem<Value>], placeholder: String = "Choose", disabled: Bool = false
    ) {
        _selection = selection
        self.items = items
        self.placeholder = placeholder
        self.disabled = disabled
    }

    private var current: SelectItem<Value>? { items.first { $0.value == selection } }

    public var body: some View {
        Menu {
            Picker("", selection: $selection) {
                ForEach(items) { item in
                    Text(item.label).tag(Optional(item.value))
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: 8) {
                Text(current?.label ?? placeholder)
                    .textStyle(.body)
                    .foregroundStyle(current == nil ? Theme.mutedForeground : Theme.foreground)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Icon(.selector, size: Theme.isPhone ? 18 : 14)
                    .foregroundStyle(Theme.mutedForeground)
            }
            .padding(.horizontal, Theme.isPhone ? 14 : 10)
            .frame(height: Theme.isPhone ? 44 : 28)
            .frame(maxWidth: .infinity)
            .background(Theme.fg(hovering ? 0.07 : 0.05), in: Theme.controlShape)
            .contentShape(Theme.controlShape)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .opacity(disabled ? 0.5 : 1)
        .disabled(disabled)
        .onHover { hovering = $0 }
    }
}
