import Foundation
import ReadingCore

/// Matches the Shortcuts page's search against a command: by name (fuzzy),
/// or by keys when the query names any ("⌘⇧S", "cmd shift s", "opt k").
struct ShortcutSearch {
    private let text: String
    /// The query as key symbols, when it mentions a modifier.
    private let keys: Set<Character>?

    init(_ query: String) {
        text = query.trimmingCharacters(in: .whitespaces)
        keys = Self.keySymbols(text)
    }

    func matches(title: String, keys shortcut: String?) -> Bool {
        if text.isEmpty { return true }
        if Fuzzy.match(text, in: title) != nil { return true }
        guard let keys, let shortcut else { return false }
        return keys.isSubset(of: Set(shortcut.uppercased()))
    }

    private static let words: [String: Character] = [
        "cmd": "⌘", "command": "⌘", "shift": "⇧", "opt": "⌥", "option": "⌥", "alt": "⌥", "ctrl": "⌃",
        "control": "⌃",
    ]

    private static func keySymbols(_ query: String) -> Set<Character>? {
        var symbols = Set<Character>()
        var namesModifier = false
        let tokens = query.lowercased().split(whereSeparator: { $0 == " " || $0 == "+" })
        for token in tokens {
            if let symbol = words[String(token)] {
                symbols.insert(symbol)
                namesModifier = true
                continue
            }
            for character in token {
                if "⌘⇧⌥⌃".contains(character) { namesModifier = true }
                symbols.insert(Character(character.uppercased()))
            }
        }
        return namesModifier ? symbols : nil
    }
}
