import Testing

@testable import ReadingCore

@Suite("Fuzzy matching")
struct FuzzyMatchTests {
    @Test func missingCharacterDoesNotMatch() {
        #expect(Fuzzy.match("xyz", in: "Dynamic Dispatch") == nil)
        #expect(Fuzzy.match("dd", in: "d") == nil)
    }

    @Test func emptyQueryMatchesWithoutRanges() {
        #expect(Fuzzy.match("", in: "anything") == FuzzyMatch(score: 0, ranges: []))
        #expect(Fuzzy.match("  ", in: "anything")?.ranges == [])
    }

    @Test func ignoresCaseAndAccents() {
        #expect(Fuzzy.match("cafe", in: "Café Society")?.ranges == [0..<4])
        #expect(Fuzzy.match("TWO", in: "two ways")?.ranges == [0..<3])
    }

    @Test func spacesInTheQueryAreSeparators() {
        let match = Fuzzy.match("two ways", in: "Two Ways To Do Dynamic Dispatch")
        #expect(match?.ranges == [0..<3, 4..<8])
    }

    @Test func rangesAreCharacterOffsets() {
        #expect(Fuzzy.match("dd", in: "Dynamic Dispatch")?.ranges == [0..<1, 8..<9])
    }

    @Test func wordStartsBeatMidWordMatches() throws {
        let initials = try #require(Fuzzy.match("dd", in: "Dynamic Dispatch"))
        let inside = try #require(Fuzzy.match("dd", in: "Hidden code"))
        #expect(initials.score > inside.score)
    }

    @Test func consecutiveRunsBeatScatteredMatches() throws {
        let run = try #require(Fuzzy.match("net", in: "A network"))
        let scattered = try #require(Fuzzy.match("net", in: "A nice red tree"))
        #expect(run.score > scattered.score)
    }

    @Test func prefersTheBestAlignmentNotTheFirst() {
        // The first "a" would leave "b" far away; the later pair is a run.
        let match = Fuzzy.match("ab", in: "a xxxxxxxx ab")
        #expect(match?.ranges == [11..<13])
    }

    @Test func rankingOrdersByScoreAndKeepsTies() {
        let titles = ["Linux containers", "Lisp in small pieces", "A line of text", "Unrelated"]
        let ranked = Fuzzy.rank(titles, query: "li", text: { $0 })
        #expect(ranked.map(\.element) == ["Linux containers", "Lisp in small pieces", "A line of text"])
    }

    @Test func longTextsStayFast() {
        let text = String(repeating: "lorem ipsum dolor ", count: 40)
        #expect(Fuzzy.match("lid", in: text) != nil)
    }

    @Test func wordRangesMarkPrefixMatchesAtWordStarts() {
        #expect(Fuzzy.wordRanges("vtab poin", in: "a vtable pointer, the C++ way") == [2..<6, 9..<13])
        #expect(Fuzzy.wordRanges("table", in: "a vtable") == [])
        #expect(Fuzzy.wordRanges("CAFE", in: "Un café noir") == [3..<7])
        #expect(Fuzzy.wordRanges("", in: "x") == [])
    }
}
