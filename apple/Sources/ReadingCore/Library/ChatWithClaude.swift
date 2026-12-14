import Foundation

/// The "Chat with Claude" link: a new chat with the item as context and no
/// instruction (docs/interaction.md).
public enum ChatWithClaude {
    static let noteLimit = 6_000
    static let shortenedLine = "(Notes shortened. Ask me to read the rest from my reading list.)"

    /// Opens the Claude app.
    public static func url(for item: Item) -> URL {
        link("claude://claude.ai/new", item)
    }

    /// The browser fallback when the Claude app is not installed.
    public static func webURL(for item: Item) -> URL {
        link("https://claude.ai/new", item)
    }

    static func text(for item: Item) -> String {
        var lines = ["From my reading list:", ""]
        if !item.title.isEmpty { lines.append("- Title: \(item.title)") }
        if !item.url.isEmpty { lines.append("- Link: \(item.url)") }
        lines.append("- Item id: \(item.id)")
        if let notes = item.notes, !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines += ["", "Notes:", "", shortened(notes)]
        }
        return lines.joined(separator: "\n")
    }

    /// Cut at the last paragraph break within the limit (a hard cut when the
    /// first paragraph alone is longer).
    static func shortened(_ notes: String) -> String {
        guard notes.count > noteLimit else { return notes }
        // Two extra characters let a paragraph that ends exactly at the limit stay whole.
        let window = String(notes.prefix(noteLimit + 2))
        let cut =
            window.range(of: "\n\n", options: .backwards).map { String(window[..<$0.lowerBound]) }
            ?? String(notes.prefix(noteLimit))
        return cut + "\n\n" + shortenedLine
    }

    private static func link(_ base: String, _ item: Item) -> URL {
        let unreserved = CharacterSet(
            charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let encoded = text(for: item).addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
        return URL(string: "\(base)?q=\(encoded)") ?? URL(fileURLWithPath: "/")
    }
}
