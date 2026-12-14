import Foundation

/// The page the app was on, kept across launches so a reopen lands where
/// you left off. A review is not resumed: it reopens on Flashcards.
enum LastDestination {
    private static let key = "lastDestination"

    static func save(_ destination: AppModel.Destination) {
        let value: String? =
            switch destination {
            case .none: nil
            case .items: "items"
            case .deck, .review: "deck"
            case .item(let id): "item:" + id
            }
        UserDefaults.standard.set(value, forKey: key)
    }

    static func load() -> AppModel.Destination? {
        guard let value = UserDefaults.standard.string(forKey: key) else { return nil }
        switch value {
        case "items": return .items
        case "deck": return .deck
        default:
            guard value.hasPrefix("item:") else { return nil }
            return .item(String(value.dropFirst("item:".count)))
        }
    }
}
