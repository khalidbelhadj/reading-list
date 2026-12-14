import SwiftUI

/// A row in the sidebar or the iPhone side panel: icon, label, optional
/// trailing count. 24pt on the Mac (denser than list rows), a touch row on
/// iPhone. One active at a time.
public struct SidebarRow<Trailing: View>: View {
    let icon: TablerIcon?
    let label: String
    var count: Int?
    var active = false
    var action: () -> Void = {}
    /// What sits at the end of the row, told whether the row is hovered so an
    /// affordance can show itself only then.
    @ViewBuilder let trailing: (_ hovering: Bool) -> Trailing
    @State private var hovering = false

    public init(
        icon: TablerIcon? = nil, label: String, count: Int? = nil, active: Bool = false,
        action: @escaping () -> Void = {}, @ViewBuilder trailing: @escaping (_ hovering: Bool) -> Trailing
    ) {
        self.icon = icon
        self.label = label
        self.count = count
        self.active = active
        self.action = action
        self.trailing = trailing
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.isPhone ? 12 : 8) {
                if let icon { Icon(icon, size: Theme.isPhone ? 26 : 16).frame(width: Theme.isPhone ? 28 : nil) }
                Text(label)
                    .textStyle(.body, .medium)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let count {
                    Text(String(count))
                        .textStyle(.small)
                        .monospacedDigit()
                        .foregroundStyle(Theme.mutedForeground)
                        .contentTransition(.numericText(value: Double(count)))
                        .animation(Theme.stateMotion, value: count)
                }
            }
            .foregroundStyle(active || hovering ? Theme.foreground : Theme.mutedForeground)
            .padding(.horizontal, Theme.isPhone ? 12 : 8)
            .frame(height: Theme.isPhone ? 56 : Theme.sidebarRowHeight)
            .selectionBackground(selected: active, hovering: hovering)
            .contentShape(Theme.controlShape)
        }
        .buttonStyle(.plain)
        // Laid over the row's end rather than inside the button, so a control
        // there is its own element.
        .overlay(alignment: .trailing) {
            trailing(hovering)
                .foregroundStyle(active || hovering ? Theme.foreground : Theme.mutedForeground)
                .padding(.trailing, 8)
        }
        .onHover { hovering = $0 }
    }
}

extension SidebarRow where Trailing == EmptyView {
    public init(
        icon: TablerIcon? = nil, label: String, count: Int? = nil, active: Bool = false,
        action: @escaping () -> Void = {}
    ) {
        self.init(icon: icon, label: label, count: count, active: active, action: action) { _ in EmptyView() }
    }
}
