import DesignKit
import Foundation
import ReadingCore

/// What each palette mode shows for a query: pure functions from data to
/// rows, so the ranking can be tested without a window.
enum PaletteResults {
    static let recentLimit = 12
    static let itemLimit = 40

    /// The mode a query asks for, from its first character, and the rest of
    /// it. The prefix stays in the field as typed text, so Backspace takes it
    /// away and the palette goes back to items.
    static func parse(_ text: String) -> (mode: PaletteMode, term: String) {
        if text.hasPrefix(">") { return (.commands, String(text.dropFirst())) }
        if text.hasPrefix("/") { return (.search, String(text.dropFirst())) }
        return (.items, text)
    }

    // MARK: Go to item

    /// Recently updated items when nothing is typed, else fuzzy matches on
    /// the title (highlighted) and the domain, best first. Only when there
    /// are none is the query taken for a mistyped one.
    static func itemSections(_ items: [Item], query: String) -> [PaletteSection] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            let recent = items.sorted { $0.updatedAt > $1.updatedAt }.prefix(recentLimit)
            return [PaletteSection(id: "recent", title: "Recent", rows: recent.map { itemRow($0, matches: []) })]
        }
        // Characters scattered far apart across a long title are not a match worth showing.
        let floor = 4 * trimmed.filter { !$0.isWhitespace }.count
        let scored: [(offset: Int, item: Item, score: Int, ranges: [Range<Int>])] = items.enumerated().compactMap {
            offset, item in
            let title = Fuzzy.match(trimmed, in: item.displayTitle).flatMap { $0.score >= floor ? $0 : nil }
            let domain = item.domain.flatMap { Fuzzy.match(trimmed, in: $0) }.flatMap { $0.score >= floor ? $0 : nil }
            switch (title, domain) {
            case (let title?, let domain?): return (offset, item, max(title.score, domain.score - 4), title.ranges)
            case (let title?, nil): return (offset, item, title.score, title.ranges)
            // A domain-only match ranks below a title match of the same quality.
            case (nil, let domain?): return (offset, item, domain.score - 4, [])
            case (nil, nil): return nil
            }
        }
        if scored.isEmpty { return [PaletteSection(id: "items", rows: correctedRows(items, query: trimmed))] }
        let best = scored.sorted { $0.score != $1.score ? $0.score > $1.score : $0.offset < $1.offset }
            .prefix(itemLimit)
        return [PaletteSection(id: "items", rows: best.map { itemRow($0.item, matches: $0.ranges) })]
    }

    /// Items with every word of the query, give or take a typo, in their own order.
    private static func correctedRows(_ items: [Item], query: String) -> [PaletteRow] {
        let found = TypoCorrection.filter(items, query: query) { "\($0.displayTitle) \($0.domain ?? "")" }
        guard let found else { return [] }
        return found.elements.prefix(itemLimit).map {
            itemRow($0, matches: Fuzzy.wordRanges(found.matchedQuery, in: $0.displayTitle))
        }
    }

    private static func itemRow(_ item: Item, matches: [Range<Int>]) -> PaletteRow {
        PaletteRow(
            id: item.id, title: item.displayTitle, matches: matches, icon: item.url.isEmpty ? .fileFilled : .world,
            faviconURLs: faviconURLs(stored: item.faviconUrl, url: item.url), dot: item.dot,
            detail: item.isList ? "List" : item.domain)
    }

    // MARK: Commands

    /// Every command given, in the app's group order when nothing is typed,
    /// else ranked by fuzzy match on the title. `shortcut` gives the keys to
    /// show (the built-in ones unless someone changed them).
    static func commandSections(
        _ commands: [Command], query: String, shortcut: (Command) -> String? = { $0.shortcut?.display }
    ) -> [PaletteSection] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            return CommandCategory.allCases.compactMap { category in
                let rows = commands.filter { $0.group == category }.map {
                    commandRow($0, matches: [], shortcut: shortcut($0))
                }
                return rows.isEmpty ? nil : PaletteSection(id: category.rawValue, title: category.rawValue, rows: rows)
            }
        }
        let ranked = Fuzzy.rank(commands, query: trimmed, text: \.title)
        return [
            PaletteSection(
                id: "commands",
                rows: ranked.map { commandRow($0.element, matches: $0.match.ranges, shortcut: shortcut($0.element)) })
        ]
    }

    private static func commandRow(_ command: Command, matches: [Range<Int>], shortcut: String?) -> PaletteRow {
        PaletteRow(
            id: command.id, title: command.title, matches: matches, icon: command.icon,
            detail: nil, shortcut: shortcut)
    }

    // MARK: Search in notes

    /// Full-text matches grouped under their item, like a search in files:
    /// the item's title is the heading and each match is a row with the
    /// matching words highlighted. Items keep the order of their best match.
    static func searchSections(_ results: [SearchResult]) -> [PaletteSection] {
        var order: [String] = []
        var titles: [String: String] = [:]
        var rows: [String: [PaletteRow]] = [:]
        var seen: [String: Set<String>] = [:]
        for result in results {
            guard let itemId = result.itemId else { continue }
            let text = readable(result.snippet)
            guard !text.isEmpty else { continue }
            // A card and the notes it was written in often match with the same words.
            let key = text.lowercased()
            if seen[itemId, default: []].contains(key) { continue }
            seen[itemId, default: []].insert(key)
            if rows[itemId] == nil {
                order.append(itemId)
                titles[itemId] = result.itemTitle.isEmpty ? "Untitled" : result.itemTitle
            }
            rows[itemId, default: []].append(
                PaletteRow(
                    id: result.id, title: text, matches: Fuzzy.wordRanges(result.matchedQuery, in: text),
                    icon: result.cardId == nil ? .fileText : .cards, detail: result.cardId == nil ? "Notes" : "Card"))
        }
        return order.map { PaletteSection(id: $0, title: titles[$0], rows: rows[$0] ?? []) }
    }

    /// A snippet without the markdown markers around the words.
    private static func readable(_ snippet: String) -> String {
        // The id of a link to an item, whole or cut off by either end of the snippet.
        let plain = snippet.replacingOccurrences(
            of: #"\]\([0-9a-f]{8}-[0-9a-f-]*\)?"#, with: "]", options: .regularExpression
        )
        .replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
        // A list marker (or task box) the snippet happens to start at, after an optional ellipsis.
        return plain.replacingOccurrences(
            of: #"^(…\s*)?([-*+]|\d+[.)])\s+(\[[ xX]\]\s+)?"#, with: "$1", options: .regularExpression)
    }
}
