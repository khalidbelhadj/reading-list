import Foundation
import ReadingCore

/// Believable content for the widget gallery in the system's picker and for
/// the debug screen.
enum SampleData {
    static let card = Card(
        id: "sample", itemId: "sample-item", front: "What does the forgetting curve describe?",
        back: "How memory fades roughly exponentially with time, unless the material is reviewed.",
        state: .review, due: Date(timeIntervalSince1970: 0), createdAt: Date(), updatedAt: Date())

    static let review = ReviewSummary(
        dueCount: 12, reviewedToday: 5, nextCard: card, nextCardItemTitle: "Spaced repetition and the forgetting curve",
        nextDueAt: Date().addingTimeInterval(3 * 3600))

    static let caughtUp = ReviewSummary(
        dueCount: 0, reviewedToday: 9, nextCard: nil, nextDueAt: Date().addingTimeInterval(5 * 3600 + 600))

    static let listRows: [ListRow] = [
        ListRow(id: "1", title: "Spaced repetition and the forgetting curve", domain: "gwern.net", starred: true),
        ListRow(id: "2", title: "How to build a calm interface", domain: "maggieappleton.com", starred: false),
        ListRow(id: "3", title: "Lights and shadows", domain: "ciechanow.ski", starred: false),
        ListRow(id: "4", title: "Ten things I have learned", domain: "paulgraham.com", starred: true),
        ListRow(id: "5", title: "Why we sleep", domain: "aeon.co", starred: false),
        ListRow(id: "6", title: "Notes on the new Swift concurrency", domain: "swift.org", starred: false),
        ListRow(id: "7", title: "A field guide to type design", domain: "fonts.google.com", starred: false),
    ]
}
