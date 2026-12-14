import Foundation

/// Asks the editor to scroll to the first place a search matched and select
/// it. A new request (new `id`) is honoured once, even with the same query.
public struct EditorReveal: Equatable, Sendable {
    public let id = UUID()
    public let query: String

    public init(query: String) { self.query = query }
}

/// Where in the notes a search query matched. The search index matches
/// words as prefixes, so the whole phrase is tried first, then the longest
/// word, then the rest.
public enum NoteReveal {
    public static func range(of query: String, in text: String) -> NSRange? {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        let phrase = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !phrase.isEmpty else { return nil }
        if let found = text.range(of: phrase, options: options) { return NSRange(found, in: text) }
        let words = phrase.split { !$0.isLetter && !$0.isNumber }.map(String.init).sorted { $0.count > $1.count }
        for word in words {
            if let found = text.range(of: word, options: options) { return NSRange(found, in: text) }
        }
        return nil
    }
}
