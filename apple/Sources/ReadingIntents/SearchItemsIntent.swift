import AppIntents
import Foundation
import ReadingCore

/// Searches titles, links, notes and card text, like the app's search field.
public struct SearchItemsIntent: AppIntent {
    public static let title: LocalizedStringResource = "Search Reading List"
    public static let description = IntentDescription(
        "Finds items by title, link, notes and flashcard text.", categoryName: "Reading")

    @Parameter(title: "Search for")
    public var query: String

    public static var parameterSummary: some ParameterSummary { Summary("Search Reading List for \(\.$query)") }

    public init() {}

    public func perform() async throws -> some IntentResult & ReturnsValue<[ItemEntity]> {
        guard let reader = LibraryReader.open() else { throw IntentFailure.signedOut }
        return .result(value: reader.searchItems(query).map(ItemEntity.init))
    }
}
