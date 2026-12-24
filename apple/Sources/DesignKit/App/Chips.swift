import SwiftUI

/// The size every chip under an item's title shares, the link's pill included.
/// On iPhone a thumb, not a pointer: 44pt, Apple's comfortable minimum.
enum ChipMetrics {
    static let height: CGFloat = Theme.isPhone ? 44 : 26
    static let inset: CGFloat = Theme.isPhone ? 14 : 10
    static let iconSize: CGFloat = Theme.isPhone ? 18 : 14
    static let spacing: CGFloat = Theme.isPhone ? 8 : 6
    static let text: TextStyle = Theme.isPhone ? .body : .small
}

/// "3 cards" beside the link chip: how many flashcards an item has, and one
/// tap to review just those.
public struct CardsChip: View {
    let count: Int
    let action: () -> Void

    public init(count: Int, action: @escaping () -> Void) {
        self.count = count
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: ChipMetrics.spacing) {
                Icon(.cards, size: ChipMetrics.iconSize)
                    .foregroundStyle(Theme.mutedForeground)
                Text(count == 1 ? "Review 1 card" : "Review \(count) cards")
                    .textStyle(ChipMetrics.text).lineLimit(1)
            }
            .foregroundStyle(Theme.foreground)
            .padding(.horizontal, ChipMetrics.inset)
            .frame(height: ChipMetrics.height)
            .background(Theme.fg(0.06), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Review \(count) cards")
        .accessibilityIdentifier("item-cards-chip")
    }
}

/// A state the item is in ("Starred", "Read"), beside the link chip. Shown
/// only when it holds, and not a control: the star and read toggles live in
/// the item menu and the keyboard.
public struct StatusChip: View {
    let icon: TablerIcon
    let label: String
    let tint: Color

    public init(icon: TablerIcon, label: String, tint: Color = Theme.mutedForeground) {
        self.icon = icon
        self.label = label
        self.tint = tint
    }

    public var body: some View {
        HStack(spacing: ChipMetrics.spacing) {
            Icon(icon, size: ChipMetrics.iconSize).foregroundStyle(tint)
            Text(label).textStyle(ChipMetrics.text).lineLimit(1)
        }
        .foregroundStyle(Theme.foreground)
        .padding(.horizontal, ChipMetrics.inset)
        .frame(height: ChipMetrics.height)
        .background(Theme.fg(0.06), in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

/// The capture sheet's offer when the clipboard holds a link: "Paste link
/// from clipboard: example.com". A prominent capsule, the sheet's first
/// choice.
public struct ClipboardChip: View {
    let domain: String
    let action: () -> Void

    public init(domain: String, action: @escaping () -> Void) {
        self.domain = domain
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Icon(.clipboard, size: Theme.isPhone ? 18 : 14)
                Text("Paste link from clipboard")
                    .foregroundStyle(Theme.foreground)
                if !domain.isEmpty {
                    Text(domain)
                        .foregroundStyle(Theme.mutedForeground)
                        .lineLimit(1)
                }
            }
            .textStyle(.body, .medium)
            .padding(.horizontal, 14)
            .frame(height: Theme.isPhone ? 44 : 32)
            .background(Theme.primary.opacity(0.12), in: Capsule())
            .foregroundStyle(Theme.primary)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
