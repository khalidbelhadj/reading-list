import AppIntents
import Foundation
import ReadingCore

/// How many flashcards are due now.
public struct DueCountIntent: AppIntent {
    public static let title: LocalizedStringResource = "Cards due"
    public static let description = IntentDescription(
        "Tells you how many flashcards are due.", categoryName: "Flashcards")

    public init() {}

    public func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        guard let reader = LibraryReader.open() else { throw IntentFailure.signedOut }
        let due = reader.reviewSummary().dueCount
        let sentence: LocalizedStringResource =
            due == 0 ? "You are all caught up." : due == 1 ? "1 card is due." : "\(due) cards are due."
        return .result(value: due, dialog: IntentDialog(sentence))
    }
}
