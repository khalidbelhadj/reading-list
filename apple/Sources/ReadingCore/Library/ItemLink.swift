import Foundation

/// Links between items: `readinglist://item/<id>` in notes, and the same
/// shapes opened from outside (the dev and release app schemes, or a web url
/// with `?item=<id>`).
public enum ItemLink {
    private static let schemes: Set<String> = ["readinglist", "readinglist-app", "readinglist-app-dev"]

    public static func url(for id: String) -> URL {
        URL(string: "readinglist://item/\(id)") ?? URL(fileURLWithPath: "/")
    }

    /// The item of a link in the apps' own schemes. In a note only these are links to items: any
    /// site may have an address with `?item=` in it.
    public static func appItemID(from url: URL) -> String? {
        guard let scheme = url.scheme?.lowercased(), schemes.contains(scheme), url.host?.lowercased() == "item"
        else { return nil }
        return url.path.split(separator: "/").first.map(String.init)
    }

    /// The link as notes store it. Characters of the title that markdown would read as syntax are
    /// escaped, so any title makes one whole link.
    public static func markdown(title: String, id: String) -> String {
        let line = title.split(whereSeparator: \.isNewline).joined(separator: " ")
        return "[\(escaped(line))](\(url(for: id).absoluteString))"
    }

    /// The title `markdown(title:id:)` wrote as `words`; nil when they hold other markdown.
    public static func title(from words: String) -> String? {
        var title = ""
        var isEscaped = false
        for character in words {
            if character == "\\", !isEscaped {
                isEscaped = true
            } else {
                title.append(character)
                isEscaped = false
            }
        }
        return escaped(title) == words ? title : nil
    }

    private static func escaped(_ title: String) -> String {
        title.reduce(into: "") { text, character in
            if "\\[]*_`~$<".contains(character) { text.append("\\") }
            text.append(character)
        }
    }

    public static func itemID(from url: URL) -> String? {
        if let id = appItemID(from: url) { return id }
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
