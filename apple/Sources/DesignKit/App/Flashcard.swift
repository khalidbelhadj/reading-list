import SwiftUI

/// The flashcard ("Sheet"): one quiet surface, the answer unfolding beneath
/// the front behind a hairline. Sides render markdown. Reveal is a tap on
/// the hint, or controlled by review through `revealed`.
public struct Flashcard: View {
    public enum Scale: Sendable { case review, list }

    let front: String
    let back: String
    var scale: Scale = .list
    var revealed: Binding<Bool>?
    @State private var internalRevealed = false

    public init(front: String, back: String, scale: Scale = .list, revealed: Binding<Bool>? = nil) {
        self.front = front
        self.back = back
        self.scale = scale
        self.revealed = revealed
    }

    private var isRevealed: Bool { revealed?.wrappedValue ?? internalRevealed }

    public var body: some View {
        VStack(alignment: .leading, spacing: scale == .review ? 12 : 8) {
            MarkdownView(text: front, showsCards: false)
                .textStyle(scale == .review ? .title : .body, .medium)
            if isRevealed {
                Rectangle().fill(Theme.fg(0.1)).frame(height: 1)
                MarkdownView(text: back, showsCards: false)
                    .textStyle(scale == .review ? .body : .small)
                    .foregroundStyle(Theme.mutedForeground)
            } else {
                Text(Theme.isPhone ? "Tap to show answer" : "Show answer")
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground.opacity(0.7))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        internalRevealed = true
                        revealed?.wrappedValue = true
                    }
            }
        }
        .padding(scale == .review ? 24 : 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fg(0.03), in: Theme.surfaceShape)
    }
}

/// A ```card block inside notes, drawn as a card: a quiet "Card" label, the
/// front, a hairline, the back. Read-only; editing is the notes editor's job.
public struct CardBlock: View {
    let front: String
    let back: String
    /// On the label's right: when the card is next due, on the deck.
    var caption: String?
    /// The caption in the accent, for a card that is due.
    var captionIsDue = false

    public init(front: String, back: String, caption: String? = nil, captionIsDue: Bool = false) {
        self.front = front
        self.back = back
        self.caption = caption
        self.captionIsDue = captionIsDue
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                // On the deck the caption replaces the label: every block there is a card.
                if let caption {
                    Text(caption)
                        .monospacedDigit()
                        .foregroundStyle(captionIsDue ? Theme.foreground : Theme.mutedForeground)
                } else {
                    Icon(.cards, size: 12)
                    Text("Card")
                }
            }
            .textStyle(.micro, .medium)
            .foregroundStyle(Theme.mutedForeground)
            MarkdownView(text: front, showsCards: false).textStyle(.body, .medium)
            if !back.isEmpty {
                Rectangle().fill(Theme.fg(0.1)).frame(height: 1)
                MarkdownView(text: back, showsCards: false)
                    .textStyle(.body)
                    .foregroundStyle(Theme.mutedForeground)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Set apart by its fill alone, as System Settings groups are: no border.
        .background(Theme.fg(0.045), in: Theme.controlShape)
    }
}
