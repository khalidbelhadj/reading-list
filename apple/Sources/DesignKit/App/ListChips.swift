import SwiftUI

/// The lists an item is in, beside its link chip. Pressing it chooses lists.
/// An item in none has no chip: the item menu, a drag or ⌘⇧A puts it in one.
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
                ForEach(lists.prefix(Self.named)) { list in
                    HStack(spacing: 4) {
                        ListDot(list.color, size: ChipMetrics.iconSize)
                        Text(list.title).textStyle(ChipMetrics.text).lineLimit(1)
                    }
                }
                if lists.count > Self.named {
                    Text("+\(lists.count - Self.named)").textStyle(ChipMetrics.text)
                        .foregroundStyle(Theme.mutedForeground)
                }
            }
            .foregroundStyle(Theme.foreground)
            .padding(.horizontal, ChipMetrics.inset)
            .frame(height: ChipMetrics.height)
            .background(Theme.fg(0.06), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("In \(lists.map(\.title).joined(separator: ", ")). Change lists")
        .accessibilityIdentifier("item-lists-chip")
    }
}

/// A list's colour as part of its title: the dot before the name, which opens the presets.
public struct ListColorButton: View {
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
    @State private var hovering = false
    private static let dot: CGFloat = Theme.isPhone ? 16 : 18
    /// Of the page's title.
    private static let capHeight: CGFloat = Theme.isPhone ? 17 : 20

    public init(presets: [Preset], selection: Binding<String>) {
        self.presets = presets
        _selection = selection
    }

    public var body: some View {
        let current = presets.first { $0.id == selection } ?? presets.last
        Button {
            isChoosing.toggle()
        } label: {
            Circle().fill(current?.color ?? Theme.mutedForeground)
                .frame(width: Self.dot, height: Self.dot)
                // A quiet ring answers the pointer: at rest it is only the title's dot.
                .overlay { Circle().stroke(Theme.fg(hovering || isChoosing ? 0.16 : 0), lineWidth: 3).padding(-4) }
                .contentShape(Circle().inset(by: Theme.isPhone ? -14 : -7))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Theme.stateMotion, value: hovering)
        .tooltip("Colour")
        // Centred on the capitals of the title's first line.
        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + Self.capHeight / 2 }
        .accessibilityLabel("Colour, \(current?.name ?? "none")")
        .accessibilityIdentifier("list-color")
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
