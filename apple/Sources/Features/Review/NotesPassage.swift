import DesignKit
import NoteEditor
import SwiftUI

/// The way between a review's card and its notes, on the Mac and iPhone. The
/// card is its block in the notes: going in, its text stays exactly where
/// it is while its surface settles into the block's and the rest of the
/// notes fades in around it. Coming back is the same in reverse, from
/// wherever the block has been scrolled to.
@MainActor
@Observable
final class NotesPassage {
    /// Scales the whole passage, so its parts keep their places in it: lower is faster.
    private static let pace = 0.55
    @ObservationIgnored let anchor = NoteCardAnchor()
    @ObservationIgnored private let review: ReviewModel
    var card = CardPassage()
    /// The notes are there, and the card is gone into them.
    private(set) var isOpen = false

    init(review: ReviewModel) { self.review = review }

    func notesChanged(from before: ReviewModel.CardNotes?, to notes: ReviewModel.CardNotes?) {
        guard let notes else { return reset() }
        if notes.isClosing { Task { await close(notes) } } else if before == nil { Task { await open(notes) } }
    }

    /// Back from another page, with the notes left open: no passage, they are just there.
    func arrive() {
        guard let notes = review.notes else { return }
        if notes.isClosing { return review.notesClosed() }
        card = CardPassage(opacity: 0, notesOpacity: 1, surroundings: 0)
        isOpen = true
    }

    private func isStillOn(_ notes: ReviewModel.CardNotes) -> Bool { review.notes?.cardId == notes.cardId }

    private func open(_ notes: ReviewModel.CardNotes) async {
        withAnimation(.easeOut(duration: 0.16 * Self.pace)) { card.surroundings = 0 }
        let target = card.top - NoteCardAnchor.questionDrop
        // The editor is made and laid out over the next frames.
        var landed: CGFloat?
        for _ in 0..<20 where landed == nil {
            try? await Task.sleep(for: .milliseconds(16))
            landed = anchor.place(notes.cardId, at: target)
        }
        guard isStillOn(notes) else { return }
        card.blockSize = anchor.size(of: notes.cardId)
        withAnimation(.smooth(duration: 0.46 * Self.pace)) {
            card.settled = landed == nil ? 0 : 1
            // Nothing, unless the block is too near an end of the notes to scroll all the way.
            card.offset = landed.map { $0 - target } ?? 0
        }
        withAnimation(.easeInOut(duration: 0.4 * Self.pace).delay(0.06 * Self.pace)) { card.notesOpacity = 1 }
        // Over a block that by now looks the same.
        withAnimation(.easeInOut(duration: 0.24 * Self.pace).delay(0.34 * Self.pace)) { card.opacity = 0 }
        try? await Task.sleep(for: .seconds(0.62 * Self.pace))
        anchor.release()
        guard isStillOn(notes) else { return }
        review.answerSeenInNotes()
        isOpen = true
        if notes.isEditing { anchor.edit(notes.cardId) }
    }

    private func close(_ notes: ReviewModel.CardNotes) async {
        // Asked for on the way in: arrive first.
        for _ in 0..<80 where !isOpen && isStillOn(notes) { try? await Task.sleep(for: .milliseconds(16)) }
        guard isStillOn(notes) else { return }
        isOpen = false
        #if os(iOS)
            anchor.endEditing()
        #endif
        review.dropDeletedCards()
        // The last edits are saved and the card is laid out with them.
        try? await Task.sleep(for: .milliseconds(32))
        let block = review.current?.id == notes.cardId ? anchor.visibleTop(of: notes.cardId) : nil
        card.blockSize = anchor.size(of: notes.cardId)
        card.settled = block == nil ? 0 : 1
        card.offset = block.map { $0 + NoteCardAnchor.questionDrop - card.top } ?? 0
        withAnimation(.easeInOut(duration: 0.16 * Self.pace)) { card.opacity = 1 }
        withAnimation(.easeInOut(duration: 0.3 * Self.pace).delay(0.12 * Self.pace)) { card.notesOpacity = 0 }
        withAnimation(.smooth(duration: 0.46 * Self.pace).delay(0.12 * Self.pace)) {
            card.settled = 0
            card.offset = 0
        }
        withAnimation(.easeInOut(duration: 0.26 * Self.pace).delay(0.36 * Self.pace)) { card.surroundings = 1 }
        try? await Task.sleep(for: .seconds(0.66 * Self.pace))
        if isStillOn(notes) { review.notesClosed() }
    }

    private func reset() {
        isOpen = false
        card = CardPassage(top: card.top)
    }
}

/// Where the review's card is on its way into the notes or back.
struct CardPassage: Equatable {
    /// The card's top in the window, where the page lays it out.
    var top: CGFloat = 0
    /// How far from there it is drawn.
    var offset: CGFloat = 0
    var opacity = 1.0
    /// 0 with the card's own surface, 1 with its block's.
    var settled = 0.0
    var blockSize: CGSize?
    var notesOpacity = 0.0
    /// The source above the card, "Show answer" in it, the controls under it and the title bar.
    var surroundings = 1.0

    var isAtRest: Bool { settled == 0 && offset == 0 && notesOpacity == 0 }
}

/// The review card's surface, which becomes the one its block has in the notes.
struct CardSurface: View {
    let card: CardPassage

    var body: some View {
        GeometryReader { geometry in
            let block = card.blockSize ?? geometry.size
            let progress = card.settled
            let width = geometry.size.width + (block.width - geometry.size.width) * progress
            let height = geometry.size.height + (block.height - geometry.size.height) * progress
            let shape = Theme.shape(
                Theme.radiusSurface + (Theme.radiusControl - Theme.radiusSurface) * progress)
            ZStack {
                // Solid, so the notes arriving behind it do not show through.
                shape.fill(Theme.background)
                shape.fill(Theme.fg(0.03)).opacity(1 - progress)
                shape.fill(Theme.surface).opacity(progress)
                shape.strokeBorder(Theme.border, lineWidth: 1).opacity(progress)
            }
            .frame(width: width, height: height)
            .offset(
                x: (geometry.size.width - width) / 2, y: -NoteCardAnchor.questionDrop * progress)
        }
    }
}
