import SwiftUI

/// The header of a list's group: its dot and name, which open the list, its
/// flashcards, how many items it shows, and a chevron of its own that folds the group.
public struct ListHeaderRow: View {
    let title: String
    let color: Color
    let count: Int
    let cardCount: Int
    let starred: Bool
    @Binding var expanded: Bool
    var selected = false
    /// Something is held over the group, about to go in.
    var isTargeted = false
    let action: () -> Void
    @State private var hovering = false

    public init(
        title: String, color: Color, count: Int, cardCount: Int = 0, starred: Bool = false, expanded: Binding<Bool>,
        selected: Bool = false, isTargeted: Bool = false, action: @escaping () -> Void
    ) {
        self.title = title
        self.color = color
        self.count = count
        self.cardCount = cardCount
        self.starred = starred
        _expanded = expanded
        self.selected = selected
        self.isTargeted = isTargeted
        self.action = action
    }

    private static let height: CGFloat = Theme.isPhone ? 44 : Theme.rowHeight

    public var body: some View {
        HStack(spacing: 0) {
            Button(action: action) {
                HStack(spacing: Theme.isPhone ? 12 : 8) {
                    ListDot(color, size: Theme.isPhone ? 24 : 16)
                    Text(title)
                        .textStyle(.body, .medium)
                        .foregroundStyle(Theme.foreground)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ItemMarks(cardCount: cardCount, starred: starred)
                    Text(String(count))
                        .textStyle(.small)
                        .monospacedDigit()
                        .foregroundStyle(Theme.mutedForeground)
                        .contentTransition(.numericText(value: Double(count)))
                        .animation(Theme.stateMotion, value: count)
                        .accessibilityLabel(count == 1 ? "1 item" : "\(count) items")
                }
                .padding(.leading, Theme.isPhone ? 12 : 8)
                .frame(height: Self.height)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            chevron
        }
        .selectionBackground(selected: selected, hovering: hovering)
        .overlay {
            if isTargeted { Theme.controlShape.strokeBorder(Theme.primary, lineWidth: 1.5) }
        }
        .contentShape(Theme.controlShape)
        #if os(iOS)
            // Held for its menu, the row itself rises, not the whole cell with its margins.
            .contentShape(.contextMenuPreview, Theme.controlShape)
        #endif
        .onHover { hovering = $0 }
    }

    private var chevron: some View {
        Button {
            withAnimation(Theme.layoutMotion) { expanded.toggle() }
        } label: {
            Icon(.chevronRight, size: Theme.isPhone ? 16 : 12)
                .foregroundStyle(Theme.mutedForeground)
                .rotationEffect(.degrees(expanded ? 90 : 0))
                .frame(width: Theme.isPhone ? 44 : 26, height: Self.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(expanded ? "Fold \(title)" : "Unfold \(title)")
    }
}
