import SwiftUI

/// A link as a quiet chip: favicon, domain, in a rounded fill. Under an
/// item's title it is tappable (opens the link) and long-pressable (copies
/// it); the gestures are the caller's.
public struct LinkChip: View {
    let url: String
    let domain: String
    var storedFaviconURL: String?

    public init(url: String, domain: String, storedFaviconURL: String? = nil) {
        self.url = url
        self.domain = domain
        self.storedFaviconURL = storedFaviconURL
    }

    public var body: some View {
        HStack(spacing: 6) {
            Favicon(url: url, storedFaviconURL: storedFaviconURL, size: Theme.isPhone ? 20 : 14)
            Text(domain)
                .textStyle(.small)
                .lineLimit(1)
            Icon(.externalLink, size: Theme.isPhone ? 16 : 12)
                .foregroundStyle(Theme.mutedForeground)
        }
        .foregroundStyle(Theme.foreground)
        .padding(.horizontal, 10)
        .frame(height: Theme.isPhone ? 36 : 26)
        .background(Theme.fg(0.06), in: Capsule())
        .contentShape(Capsule())
        .accessibilityLabel("Link, \(domain)")
    }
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
            HStack(spacing: 6) {
                Icon(.cards, size: 14)
                    .foregroundStyle(Theme.mutedForeground)
                Text(count == 1 ? "Review 1 card" : "Review \(count) cards").textStyle(.small).lineLimit(1)
            }
            .foregroundStyle(Theme.foreground)
            .padding(.horizontal, 10)
            .frame(height: Theme.isPhone ? 32 : 26)
            .background(Theme.fg(0.06), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Review \(count) cards")
        .accessibilityIdentifier("item-cards-chip")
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
