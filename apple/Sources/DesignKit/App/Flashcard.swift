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
    /// How much of "Show answer" shows: review fades it before the card gives way to its notes.
    var hintOpacity: Double
    /// False when the review draws the surface itself, to turn it into the block's.
    var drawsSurface: Bool
    @State private var internalRevealed = false

    public init(
        front: String, back: String, scale: Scale = .list, revealed: Binding<Bool>? = nil, hintOpacity: Double = 1,
        drawsSurface: Bool = true
    ) {
        self.front = front
        self.back = back
        self.scale = scale
        self.revealed = revealed
        self.hintOpacity = hintOpacity
        self.drawsSurface = drawsSurface
    }

    private var isRevealed: Bool { revealed?.wrappedValue ?? internalRevealed }

    public var body: some View {
        VStack(alignment: .leading, spacing: scale == .review ? Self.ruleGap : 8) {
            // In review, set line for line as the notes set the card's block: going into them,
            // the text stays as it is.
            MarkdownView(text: front, showsCards: false, style: scale == .review ? .note : .body)
            if isRevealed {
                Rectangle().fill(Theme.fg(0.1)).frame(height: 1)
                MarkdownView(text: back, showsCards: false, style: scale == .review ? .note : .body)
                    .foregroundStyle(scale == .review ? Theme.foreground : Theme.mutedForeground)
                    .padding(.top, scale == .review ? TextStyle.note.leading : 0)
            } else if scale == .list || !Theme.isPhone {
                // On iPhone a review has a Show answer button, right under the thumb.
                Text("Show answer")
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground.opacity(0.7))
                    .opacity(hintOpacity)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        internalRevealed = true
                        revealed?.wrappedValue = true
                    }
            }
        }
        .padding(.horizontal, scale == .review ? Self.reviewPadding.width : 16)
        .padding(.vertical, scale == .review ? Self.reviewPadding.height : 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fg(drawsSurface ? 0.03 : 0), in: Theme.surfaceShape)
    }

    /// Around a review card's text. On iPhone the sides are the notes' own (`Metrics.cardInset`): the
    /// card and its block are as wide as each other there, and their lines must break alike.
    public static let reviewPadding = Theme.isPhone ? CGSize(width: 14, height: 18) : CGSize(width: 24, height: 24)

    /// Either side of the hairline: with it, as tall as the "Back" row in the notes (30).
    private static let ruleGap: CGFloat = 14.5
}

/// A ```card block inside notes, drawn as a card: a quiet "Card" label, the
/// front, a hairline, the back. Read-only; editing is the notes editor's job.
public struct CardBlock: View {
    let front: String
    let back: String

    public init(front: String, back: String) {
        self.front = front
        self.back = back
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Icon(.cards, size: 12)
                Text("Card")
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
