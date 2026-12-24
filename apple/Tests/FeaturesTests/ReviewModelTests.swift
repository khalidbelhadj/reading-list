import Foundation
import Testing

@testable import Features
@testable import ReadingCore

@MainActor
struct ReviewModelTests {
    private func review() throws -> (review: ReviewModel, library: Library, itemId: String) {
        let library = Library(store: try LocalStore.inMemory())
        let notes = ["aaaa1111", "bbbb2222"].map { "```card id=\($0)\nQ\n---\nA\n```" }.joined(separator: "\n\n")
        let itemId = library.createItem(url: "https://example.com", title: "T", notes: notes)
        let queue = ReviewQueue(scope: .new, cards: library.cards, items: library.items, now: Date())
        return (ReviewModel(queue: queue, library: library), library, itemId)
    }

    @Test func notesOpenAroundTheCardAndComeBackToIt() throws {
        let (review, _, itemId) = try review()
        let card = try #require(review.current)
        review.openNotes(editing: true)
        #expect(review.notes == .init(itemId: itemId, cardId: card.id, isEditing: true))
        review.closeNotes()
        #expect(review.notes?.isClosing == true)
        review.notesClosed()
        #expect(review.notes == nil)
        #expect(review.current?.id == card.id)
    }

    @Test func aCardDeletedInTheNotesLeavesTheQueue() throws {
        let (review, library, itemId) = try review()
        let card = try #require(review.current)
        let kept = try #require(review.remaining.last)
        review.openNotes()
        review.answerSeenInNotes()
        library.setNotes(itemId, "```card id=\(kept.id)\nQ\n---\nA\n```")
        review.dropDeletedCards()
        #expect(review.remaining.map(\.id) == [kept.id])
        #expect(kept.id != card.id)
        #expect(!review.isRevealed)
    }

    @Test func undoDoesNotBringBackACardDeletedInTheNotes() throws {
        let (review, library, itemId) = try review()
        let kept = try #require(review.remaining.last)
        review.reveal()
        review.rate(.good)
        #expect(review.canUndo)
        library.setNotes(itemId, "```card id=\(kept.id)\nQ\n---\nA\n```")
        review.dropDeletedCards()
        #expect(!review.canUndo)
        #expect(review.remaining.map(\.id) == [kept.id])
    }

    @Test func aCardRatedInAnotherWindowIsNotAskedAgain() throws {
        let (review, _, _) = try review()
        let first = try #require(review.current)
        review.reveal()
        review.cardRatedElsewhere(first.id)
        #expect(review.remaining.count == 1)
        #expect(review.current?.id != first.id)
        #expect(!review.isRevealed)
    }
}
