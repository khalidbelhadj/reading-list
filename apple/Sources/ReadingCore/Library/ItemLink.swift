import Foundation

/// Links between items: `readinglist://item/<id>` in notes, and the same
/// shapes opened from outside (the dev and release app schemes, or a web url
/// with `?item=<id>`).
public enum ItemLink {
    private static let schemes: Set<String> = ["readinglist", "readinglist-app", "readinglist-app-dev"]

    public static func url(for id: String) -> URL {
        URL(string: "readinglist://item/\(id)") ?? URL(fileURLWithPath: "/")
    }

    public static func itemID(from url: URL) -> String? {
        if let scheme = url.scheme?.lowercased(), schemes.contains(scheme) {
            guard url.host?.lowercased() == "item" else { return nil }
            let id = url.path.split(separator: "/").first.map(String.init)
            return id?.isEmpty == false ? id : nil
        }
        guard ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }
        let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
            .first { $0.name == "item" }?.value
        return id?.isEmpty == false ? id : nil
    }
}

extension Library {
    /// Items and lists whose notes link to this one, newest first.
    public func backlinks(to itemID: String) -> [Item] {
        let needle = "://item/\(itemID)"
        return itemsAndLists.filter { item in
            guard item.id != itemID, let notes = item.notes else { return false }
            return Self.containsLink(notes, needle)
        }
    }

    /// The id must end at the link's end: `item/abc` is not a link to `abcd`.
    private static func containsLink(_ notes: String, _ needle: String) -> Bool {
        var searchRange = notes.startIndex..<notes.endIndex
        while let found = notes.range(of: needle, range: searchRange) {
            let next = notes[found.upperBound...].first
            if next.map({ !($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) ?? true { return true }
            searchRange = found.upperBound..<notes.endIndex
        }
        return false
    }
}
