import Foundation
import ReadingCore
import Testing

@testable import NoteEditor

@Suite("Links to items as markdown")
struct ItemLinkCommandTests {
    private func context(_ marked: String) -> EditorContext {
        let source = marked as NSString
        let start = source.range(of: "«")
        let end = source.range(of: "»")
        let text = marked.replacingOccurrences(of: "«", with: "").replacingOccurrences(of: "»", with: "")
        if start.location != NSNotFound {
            return EditorContext(
                text: text, selection: NSRange(location: start.location, length: end.location - start.location - 1))
        }
        let caret = source.range(of: "|")
        return EditorContext(
            text: source.replacingCharacters(in: caret, with: ""),
            selection: NSRange(location: caret.location, length: 0))
    }

    @Test func aLinkInAnAppSchemeIsAnItemLink() {
        let text = "see [the *talk*](readinglist://item/abc) ok"
        let document = MarkdownParser.parse(text as NSString)
        let runs = MarkdownStyler.styling(forLine: 0, in: document, text: text as NSString).runs
        #expect(runs.map(\.style) == [.itemLink(id: "abc", words: "the *talk*")])
        #expect(runs.first?.range == NSRange(location: 4, length: 36))
    }

    @Test func aWebAddressWithAnItemInItStaysAWebLink() {
        let text = "[shop](https://shop.example/?item=3)"
        let document = MarkdownParser.parse(text as NSString)
        let runs = MarkdownStyler.styling(forLine: 0, in: document, text: text as NSString).runs
        #expect(runs.map(\.style) == [.link("https://shop.example/?item=3")])
    }

    @Test func theSearchIsWhatFollowsTheBracketsWhileTheCaretIsInIt() {
        func query(_ marked: String) -> String? {
            let context = context(marked)
            return ItemLinkCommands.query(
                in: NSRange(location: 2, length: context.text.length - 2), of: context)
        }
        #expect(query("a [[bay|es") == "bayes")
        #expect(query("a [[|") == "")
        #expect(query("a [[bayes the|") == "bayes the")
        #expect(query("a [[ |") == nil)
        #expect(query("a [[x]]|") == nil)
        #expect(query("a [|[x") == nil)
        #expect(query("a [[" + String(repeating: "x", count: 61) + "|") == nil)
    }

    @Test func linksGoInProseAndCardsButNotInCode() {
        #expect(ItemLinkCommands.begin(in: context("a |"))?.edit.replacement == "[[")
        #expect(ItemLinkCommands.begin(in: context("```card id=1\nq|\n---\na\n```")) != nil)
        #expect(ItemLinkCommands.begin(in: context("```\nlet x|\n```")) == nil)
        #expect(ItemLinkCommands.begin(in: context("$$\nx|\n$$")) == nil)
        #expect(ItemLinkCommands.begin(in: context("a `b|c` d")) == nil)
        #expect(ItemLinkCommands.begin(in: context("a `bc`| d")) != nil)
        #expect(ItemLinkCommands.begin(in: context("a $x|y$ d")) == nil)
        #expect(ItemLinkCommands.begin(in: context("a $xy$| d")) != nil)
    }

    @Test func selectedWordsStartTheSearch() {
        let begun = ItemLinkCommands.begin(in: context("see «the talk » now"))
        #expect(begun?.words == "the talk")
        #expect(begun?.edit.replacement == "[[the talk")
        #expect(begun?.edit.range == NSRange(location: 4, length: 8))
        #expect(ItemLinkCommands.begin(in: context("«two\nlines»"))?.words == nil)
    }

    @Test func aTitleIsEscapedAndSelectedWordsKeepTheirFormatting() {
        let range = NSRange(location: 0, length: 2)
        let context = context("[[|")
        #expect(
            ItemLinkCommands.link(to: "a", title: "x[0] * $5", words: nil, replacing: range, in: context).replacement
                == #"[x\[0\] \* \$5](readinglist://item/a)"#)
        #expect(
            ItemLinkCommands.link(to: "a", title: "T", words: "the **talk**", replacing: range, in: context).replacement
                == "[the **talk**](readinglist://item/a)")
    }

    @Test func whatIsBeforeALinkCannotUndoIt() {
        func linked(after before: String, words: String? = nil) -> String {
            let context = context(before + "[[|")
            let range = NSRange(location: (before as NSString).length, length: 2)
            let edit = ItemLinkCommands.link(to: "a", title: "T", words: words, replacing: range, in: context)
            return context.text.replacingCharacters(in: edit.range, with: edit.replacement)
        }
        #expect(linked(after: "wow!") == #"wow\![T](readinglist://item/a)"#)
        #expect(linked(after: #"wow\!"#) == #"wow\![T](readinglist://item/a)"#)
        #expect(linked(after: #"a\"#) == #"a\\[T](readinglist://item/a)"#)
        #expect(linked(after: "", words: #"a\"#) == #"[a\\](readinglist://item/a)"#)
    }

    @MainActor @Test func aPillShowsTheTitleAsItIs() {
        func words(_ title: String) -> String {
            let link = ItemLink.markdown(title: title, id: "a")
            let words = String(link.dropFirst().prefix(link.count - "[](readinglist://item/a)".count))
            return ItemPill(id: "a", words: words, target: nil, text: FontSpec(size: 15, weight: 400)).words
        }
        #expect(words("http://x.com/a_b") == "http://x.com/a_b")
        #expect(words("x[0] * $5 &amp; more") == "x[0] * $5 &amp; more")
    }

    @Test func theSlashMenuOffersItOnlyWithItemsToLinkTo() {
        #expect(SlashCommands.matches("link", inCard: true).map(\.command) == [.itemLink, .link])
        #expect(SlashCommands.matches("link", inCard: false, linksItems: false).map(\.command) == [.link])
    }
}
