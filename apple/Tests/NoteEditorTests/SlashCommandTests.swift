import Foundation
import Testing

@testable import NoteEditor

/// Runs a slash command on a fixture where `|` is the caret, which sits
/// right after the `/query`.
private func slash(_ command: SlashCommand, _ marked: String, id: String? = nil) -> String {
    let caret = (marked as NSString).range(of: "|").location
    let text = (marked as NSString).replacingCharacters(in: NSRange(location: caret, length: 1), with: "") as NSString
    let start = text.range(of: "/", options: .backwards, range: NSRange(location: 0, length: caret)).location
    let context = EditorContext(text: text as String, selection: NSRange(location: caret, length: 0))
    let edit = SlashCommands.apply(command, replacing: NSRange(location: start, length: caret - start), in: context)
    var result = text.replacingCharacters(in: edit.range, with: edit.replacement) as NSString
    result = result.replacingCharacters(in: edit.selection, with: "|") as NSString
    if let id {
        // Card ids are random; tests name them.
        let pattern = try? NSRegularExpression(pattern: "id=[0-9a-f]+")
        let full = NSRange(location: 0, length: result.length)
        return pattern?.stringByReplacingMatches(in: result as String, range: full, withTemplate: "id=\(id)")
            ?? result as String
    }
    return result as String
}

private func query(_ marked: String, anchor: Int) -> String? {
    let caret = (marked as NSString).range(of: "|").location
    let text = marked.replacingOccurrences(of: "|", with: "")
    let context = EditorContext(text: text, selection: NSRange(location: caret, length: 0))
    return SlashCommands.query(anchor: anchor, in: context)?.query
}

private func opens(_ text: String, at location: Int) -> Bool {
    SlashCommands.canOpen(
        at: location, in: EditorContext(text: text, selection: NSRange(location: location, length: 0)))
}

@Suite("Slash commands")
struct SlashCommandTests {
    @Test func opensAtLineStartOrAfterSpace() {
        #expect(opens("/", at: 0))
        #expect(opens("one\n/", at: 4))
        #expect(opens("one /", at: 4))
        #expect(!opens("and/", at: 3))
        #expect(!opens("https:/", at: 6))
    }

    @Test func doesNotOpenInCode() {
        #expect(!opens("```\n/\n```", at: 4))
    }

    @Test func queryRunsFromSlashToCaret() {
        #expect(query("a /hea|", anchor: 2) == "hea")
        #expect(query("a /|", anchor: 2) == "")
        #expect(query("a /he x|", anchor: 2) == nil)
        #expect(query("a |/he", anchor: 2) == nil)
    }

    @Test func emptyQueryListsEverything() {
        #expect(SlashCommands.matches("", inCard: false).count == SlashCommand.allCases.count)
    }

    @Test func titlePrefixesComeFirst() {
        #expect(SlashCommands.matches("bo", inCard: false).first?.command == .bold)
        #expect(
            SlashCommands.matches("head", inCard: false).map(\.command).prefix(3) == [.heading1, .heading2, .heading3])
    }

    @Test func keywordsMatch() {
        #expect(SlashCommands.matches("todo", inCard: false).first?.command == .taskList)
        #expect(SlashCommands.matches("hr", inCard: false).first?.command == .divider)
        #expect(SlashCommands.matches("card", inCard: false).first?.command == .flashcard)
    }

    @Test func cardsHideBlockCommands() {
        let commands = SlashCommands.matches("", inCard: true).map(\.command)
        #expect(!commands.contains(.flashcard))
        #expect(!commands.contains(.divider))
        #expect(!commands.contains(.codeBlock))
    }

    @Test func wordStartsBeforeKeywords() {
        #expect(
            SlashCommands.matches("c", inCard: false).map(\.command).prefix(3) == [.codeBlock, .inlineCode, .flashcard])
    }

    @Test func oneLetterSkipsLooseMatches() {
        #expect(!SlashCommands.matches("c", inCard: false).map(\.command).contains(.italic))
    }

    @Test func keywordMatchesSayWhy() {
        #expect(SlashCommands.matches("todo", inCard: false).first?.keyword == "todo")
    }

    @Test func noMatch() { #expect(SlashCommands.matches("zzz", inCard: false).isEmpty) }

    @Test func headingOnABlankLine() { #expect(slash(.heading2, "one\n/h2|") == "one\n## |") }

    @Test func headingReplacesAListMarker() { #expect(slash(.heading1, "- item /h1|") == "# item|") }

    @Test func bulletKeepsTheLineText() { #expect(slash(.bulletList, "words /bul|") == "- words|") }

    @Test func taskReplacesABullet() { #expect(slash(.taskList, "- a /todo|") == "- [ ] a|") }

    @Test func numberedList() { #expect(slash(.numberedList, "/num|") == "1. |") }

    @Test func quote() { #expect(slash(.quote, "/quo|") == "> |") }

    @Test func boldInsertsAPair() { #expect(slash(.bold, "a /bold|") == "a **|**") }

    @Test func link() { #expect(slash(.link, "see /link|") == "see [|]()") }

    @Test func codeBlockOnABlankLine() { #expect(slash(.codeBlock, "a\n/code|") == "a\n```\n|\n```") }

    @Test func bothKindsOfCodeAreOffered() {
        let commands = SlashCommands.matches("code", inCard: false).map(\.command)
        #expect(commands.prefix(2) == [.codeBlock, .inlineCode])
    }

    @Test func codeBlockAroundTheSelectedLines() throws {
        let context = EditorContext(text: "a\nif x {\n  y\n}\nb", selection: NSRange(location: 3, length: 11))
        let edit = try #require(LinePrefixCommands.codeBlock(in: context))
        #expect(
            context.text.replacingCharacters(in: edit.range, with: edit.replacement)
                == "a\n```\nif x {\n  y\n}\n```\nb")
    }

    @Test func dividerOnABlankLine() { #expect(slash(.divider, "a\n\n/hr|\nb") == "a\n\n---\n|\nb") }

    @Test func emptyCardOnABlankLine() {
        #expect(slash(.flashcard, "a\n\n/card|", id: "x") == "a\n\n```card id=x\n|\n---\n\n```")
    }

    @Test func cardAfterAParagraph() {
        #expect(
            slash(.flashcard, "Some text /card|\n\nnext", id: "x")
                == "Some text\n\n```card id=x\n|\n---\n\n```\n\nnext")
    }

    @Test func cardInsideACardOnlyRemovesTheQuery() {
        #expect(slash(.flashcard, "```card id=a\nq /card|\n---\nb\n```") == "```card id=a\nq|\n---\nb\n```")
    }

    @Test func singleEditKeepsSurroundingText() {
        let old = "abc😀def" as NSString
        let new = "abc😀Xdef" as NSString
        let edit = EditorEdit.between(old, and: new, selection: NSRange(location: 0, length: 0))
        #expect(old.replacingCharacters(in: edit.range, with: edit.replacement) == new as String)
    }
}
