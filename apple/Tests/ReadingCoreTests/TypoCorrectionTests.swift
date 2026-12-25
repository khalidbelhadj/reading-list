import Foundation
import Testing

@testable import ReadingCore

@Suite("Typo correction")
struct TypoCorrectionTests {
    private let vocabulary = [
        "database", "databases", "internals", "linux", "lorem", "form", "cat", "category", "2024",
    ]

    private func correct(_ query: String) -> [[String]]? {
        TypoCorrection.alternatives(for: query, among: vocabulary)
    }

    @Test(arguments: ["databsae", "databse", "dattabase", "datebase", "Dätabsae"])
    func eachKindOfMistakeIsCorrected(_ typed: String) {
        #expect(correct(typed) == [["database"]])
    }

    @Test func aHalfTypedWordIsComparedWithTheStartOfWords() {
        #expect(correct("databsa") == [["databas"]])
    }

    @Test func wordsThatAreRightStayAsTyped() {
        #expect(correct("inter databsae") == [["inter"], ["database"]])
        #expect(correct("data intern") == nil)
    }

    @Test func shortWordsAndNumbersAreNotCorrected() {
        #expect(correct("cta") == nil)
        #expect(correct("2025") == nil)
        #expect(correct("") == nil)
    }

    @Test func longerWordsMayHaveTwoMistakes() {
        #expect(correct("intrenasl") == [["internals"]])
        #expect(correct("linxi") == nil)
    }

    @Test func aWordNearNothingLeavesTheQueryAlone() {
        #expect(correct("databsae zebra") == nil)
    }

    @Test func theSameFirstLetterAndWholeWordsComeFirst() {
        #expect(correct("lorm") == [["lorem"]])
        #expect(correct("cats") == [["cat"]])
    }
}
