import AppIntents
import Foundation
import ReadingCore

/// A saved item as Shortcuts, Siri and Spotlight see it.
public struct ItemEntity: AppEntity {
    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Item")
    public static let defaultQuery = ItemEntityQuery()

    public let id: String

    @Property(title: "Title")
    public var title: String

    @Property(title: "Link")
    public var url: URL?

    private let domain: String?

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)", subtitle: domain.map { LocalizedStringResource(stringLiteral: $0) })
    }

    init(_ item: Item) {
        id = item.id
        domain = item.domain
        title = item.displayTitle
        url = URL(string: item.url)
    }
}

/// Finds items in the local database, read-only: it runs wherever the system
/// asks (the app, the widget extension, the Shortcuts host).
public struct ItemEntityQuery: EntityStringQuery {
    public init() {}

    public func entities(for identifiers: [String]) async throws -> [ItemEntity] {
        (LibraryReader.open()?.items(ids: identifiers) ?? []).map(ItemEntity.init)
    }

    public func entities(matching string: String) async throws -> [ItemEntity] {
        (LibraryReader.open()?.searchItems(string) ?? []).map(ItemEntity.init)
    }

    public func suggestedEntities() async throws -> [ItemEntity] {
        (LibraryReader.open()?.items(.recent, limit: 10) ?? []).map(ItemEntity.init)
    }
}
