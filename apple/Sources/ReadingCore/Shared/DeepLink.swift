import Foundation

/// Where a widget, control, shortcut or the browser extension sends the app:
/// `<scheme>://review`, `<scheme>://capture`, `<scheme>://item/<id>`. The
/// shell parses with `init(url:)` and routes; senders build with `url(scheme:)`.
public enum DeepLink: Equatable, Sendable {
    case review
    case capture
    case item(String)

    private static let schemes: Set<String> = ["readinglist", "readinglist-app", "readinglist-app-dev"]

    public init?(url: URL) {
        guard let scheme = url.scheme?.lowercased(), Self.schemes.contains(scheme) else { return nil }
        switch url.host?.lowercased() {
        case "review": self = .review
        case "capture": self = .capture
        case "item":
            guard let id = ItemLink.itemID(from: url) else { return nil }
            self = .item(id)
        default: return nil
        }
    }

    public func url(scheme: String) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        switch self {
        case .review: components.host = "review"
        case .capture: components.host = "capture"
        case .item(let id):
            components.host = "item"
            components.path = "/" + id
        }
        return components.url ?? URL(fileURLWithPath: "/")
    }
}
