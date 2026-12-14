import SwiftUI

public struct SegmentedOption<Value: Hashable>: Identifiable {
    public let value: Value
    public let label: String
    public var disabled = false
    public var id: Value { value }

    public init(value: Value, label: String, disabled: Bool = false) {
        self.value = value
        self.label = label
        self.disabled = disabled
    }
}

/// One-of-few choice shown in full: a quiet track with the chosen segment
/// raised. Two to five options; more than that is a Select.
public struct SegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [SegmentedOption<Value>]
    /// For a control that lives in a toolbar or floats over content.
    var glass = false

    public init(selection: Binding<Value>, options: [SegmentedOption<Value>], glass: Bool = false) {
        _selection = selection
        self.options = options
        self.glass = glass
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                Segment(label: option.label, selected: option.value == selection, disabled: option.disabled) {
                    selection = option.value
                }
            }
        }
        .padding(2)
        .frame(height: Theme.isPhone ? 40 : 28)
        .background(glass ? Color.clear : Theme.fg(0.05), in: Theme.controlShape)
        .glassEffect(.regular, in: Theme.controlShape, when: glass)
        .fixedSize()
    }
}

private struct Segment: View {
    let label: String
    let selected: Bool
    let disabled: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(label)
                .textStyle(.body, .medium)
                .foregroundStyle(
                    disabled
                        ? Theme.disabledForeground : selected || hovering ? Theme.foreground : Theme.mutedForeground
                )
                .padding(.horizontal, Theme.isPhone ? 10 : 10)
                .frame(maxHeight: .infinity)
                .background(selected ? Theme.background : .clear, in: Theme.shape(Theme.radiusControl - 2))
                .shadow(color: .black.opacity(selected ? 0.08 : 0), radius: 1, y: 1)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .onHover { hovering = $0 }
    }
}
