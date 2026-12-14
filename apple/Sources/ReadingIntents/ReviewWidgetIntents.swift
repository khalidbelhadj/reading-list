import AppIntents
import Foundation
import ReadingCore

/// The review widget's buttons. They run in the widget extension, change the
/// shared database (or the shared "answer shown" flag) and the system then
/// rebuilds the widget. Not offered in Shortcuts.
public struct RevealCardIntent: AppIntent {
    public static let title: LocalizedStringResource = "Show answer"
    public static let isDiscoverable = false

    @Parameter(title: "Card")
    public var cardId: String

    public init() {}

    public init(cardId: String) {
        self.cardId = cardId
    }

    public func perform() async throws -> some IntentResult {
        SharedState.app.revealedCardId = cardId
        return .result()
    }
}

public struct RateCardIntent: AppIntent {
    public static let title: LocalizedStringResource = "Rate card"
    public static let isDiscoverable = false

    @Parameter(title: "Card")
    public var cardId: String

    @Parameter(title: "Rating")
    public var ratingName: String

    public init() {}

    public init(cardId: String, rating: Rating) {
        self.cardId = cardId
        ratingName = rating.rawValue
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        let state = SharedState.app
        state.revealedCardId = nil
        guard let rating = Rating(rawValue: ratingName), let library = Library.openLocal() else {
            throw IntentFailure.signedOut
        }
        defer { library.stop() }
        // Rated on another device or in the app since the widget was drawn:
        // do nothing rather than rate the same review twice.
        if let card = library.cards.first(where: { $0.id == cardId }), ReviewQueue.isDue(card, now: Date()) {
            library.rate(cardId: cardId, rating: rating, affectsSchedule: true)
        }
        return .result()
    }
}
