import SwiftUI

/// The lists an item is in, beside its link chip, or a quiet offer to put it
/// in one. Pressing it chooses lists.
public struct ListsChip: View {
    public struct Entry: Identifiable {
        public let id: String
        let title: String
        let color: Color

        public init(id: String, title: String, color: Color) {
            self.id = id
            self.title = title
            self.color = color
        }
    }

    let lists: [Entry]
    let action: () -> Void

    public init(lists: [Entry], action: @escaping () -> Void) {
        self.lists = lists
        self.action = action
    }

    /// More names than this read as a sentence; the rest are counted.
    private static let named = 2

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if lists.isEmpty {
                    HStack(spacing: 6) {
                        Icon(.plus, size: 14)
                        Text("Add to list").textStyle(.small)
                    }
                    .foregroundStyle(Theme.mutedForeground)
                }
                ForEach(lists.prefix(Self.named)) { list in
                    HStack(spacing: 4) {
                        ListDot(list.color, size: 14)
                        Text(list.title).textStyle(.small).lineLimit(1)
                    }
                }
                if lists.count > Self.named {
                    Text("+\(lists.count - Self.named)").textStyle(.small).foregroundStyle(Theme.mutedForeground)
                }
                // Says there is room for more, once the names have replaced the offer.
                if !lists.isEmpty { Icon(.plus, size: 14).foregroundStyle(Theme.mutedForeground) }
            }
            .foregroundStyle(Theme.foreground)
            .padding(.horizontal, 10)
            .frame(height: Theme.isPhone ? 32 : 26)
            .background(Theme.fg(0.06), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            lists.isEmpty ? "Add to list" : "In \(lists.map(\.title).joined(separator: ", ")). Change lists"
        )
        .accessibilityIdentifier("item-lists-chip")
    }
}

/// A list's colour on its page: a chip that opens the presets as dots.
public struct ListColorChip: View {
    public struct Preset: Identifiable {
        public let id: String
        let color: Color

        public init(id: String, color: Color) {
            self.id = id
            self.color = color
        }

        var name: String { id.capitalized }
    }

    let presets: [Preset]
    @Binding var selection: String
    @State private var isChoosing = false

    public init(presets: [Preset], selection: Binding<String>) {
        self.presets = presets
        _selection = selection
    }

    public var body: some View {
        let current = presets.first { $0.id == selection } ?? presets.last
        Button {
            isChoosing.toggle()
        } label: {
            HStack(spacing: 6) {
                if let current { ListDot(current.color, size: 16) }
                Text(current?.name ?? "Colour").textStyle(.small)
                Icon(.chevronDown, size: 12).foregroundStyle(Theme.mutedForeground)
            }
            .foregroundStyle(Theme.foreground)
            .padding(.horizontal, 10)
            .frame(height: Theme.isPhone ? 32 : 26)
            .background(Theme.fg(0.06), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Colour, \(current?.name ?? "none")")
        .accessibilityIdentifier("list-color-chip")
        .popover(isPresented: $isChoosing, arrowEdge: Theme.isPhone ? .top : .bottom) {
            swatches.presentationCompactAdaptation(.popover)
        }
    }

    private var swatches: some View {
        let side: CGFloat = Theme.isPhone ? 44 : 28
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(side), spacing: 4), count: 5), spacing: 4) {
            ForEach(presets) { preset in
                Button {
                    selection = preset.id
                    isChoosing = false
                } label: {
                    Circle().fill(preset.color)
                        .padding(side * 0.18)
                        .overlay {
                            if preset.id == selection {
                                Circle().strokeBorder(Theme.fg(0.55), lineWidth: 1.5).padding(side * 0.05)
                            }
                        }
                        .frame(width: side, height: side)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .tooltip(preset.name)
                .accessibilityLabel(preset.name)
                .accessibilityAddTraits(preset.id == selection ? .isSelected : [])
            }
        }
        .padding(12)
    }
}
