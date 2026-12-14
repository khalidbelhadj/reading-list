import SwiftUI

/// Label, control, and a line of hint or error underneath. Vertical is the
/// form default; horizontal puts the label left and the control right, for
/// settings rows with a Switch or a Select.
public struct Field<Content: View>: View {
    public enum Orientation: Sendable { case vertical, horizontal }

    let label: String
    var hint: String?
    var error: String?
    var orientation: Orientation = .vertical
    @ViewBuilder let content: () -> Content

    public init(
        _ label: String, hint: String? = nil, error: String? = nil, orientation: Orientation = .vertical,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.label = label
        self.hint = hint
        self.error = error
        self.orientation = orientation
        self.content = content
    }

    private var note: String? { error ?? hint }

    public var body: some View {
        switch orientation {
        case .vertical:
            VStack(alignment: .leading, spacing: 6) {
                Text(label)
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                content()
                if let note { noteText(note) }
            }
        case .horizontal:
            HStack(alignment: .center, spacing: 24) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .textStyle(.body)
                        .foregroundStyle(Theme.foreground)
                    if let note { noteText(note) }
                }
                .layoutPriority(1)
                Spacer(minLength: 0)
                content()
            }
            .frame(minHeight: Theme.listRowHeight)
        }
    }

    private func noteText(_ note: String) -> some View {
        Text(note)
            .textStyle(.small)
            .foregroundStyle(error != nil ? Theme.destructive : Theme.mutedForeground)
    }
}
