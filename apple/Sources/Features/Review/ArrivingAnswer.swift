import DesignKit
import SwiftUI

/// The answer unfolding with the surface on the way into the notes, where it shows. Over the
/// card rather than in it: revealing the card would move the question.
struct ArrivingAnswer: View {
    let text: (front: String, back: String)
    let card: CardPassage

    var body: some View {
        Color.clear.overlay(alignment: .top) {
            Flashcard(
                front: text.front, back: text.back, scale: .review, revealed: .constant(true), drawsSurface: false
            )
            .fixedSize(horizontal: false, vertical: true)
        }
        .opacity(card.settled)
        .mask { CardSurface(card: card) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
