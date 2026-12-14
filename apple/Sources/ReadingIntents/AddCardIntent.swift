import AppIntents
import Foundation
import ReadingCore

/// Adds a flashcard to an item's notes (the card block is written the same
/// way the editor writes it, so it syncs and reviews like any other).
public struct AddCardIntent: AppIntent {
    public static let title: LocalizedStringResource = "Add flashcard"
    public static let description = IntentDescription("Adds a flashcard to an item.", categoryName: "Flashcards")

    @Parameter(title: "Item")
    public var item: ItemEntity

    @Parameter(title: "Front")
    public var front: String

    @Parameter(title: "Back")
    public var back: String

    public static var parameterSummary: some ParameterSummary {
        Summary("Add a card to \(\.$item) saying \(\.$front) and \(\.$back)")
    }

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let library = Library.openLocal() else { throw IntentFailure.signedOut }
        defer { library.stop() }
        guard library.items.contains(where: { $0.id == item.id }) else { throw IntentFailure.itemNotFound }
        library.makeCard(in: item.id, front: front, back: back)
        WidgetReload.requestNow()
        return .result(dialog: "Added a card.")
    }
}
