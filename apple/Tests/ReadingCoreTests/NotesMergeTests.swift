import Testing

@testable import ReadingCore

struct NotesMergeTests {
    private let base = "one\ntwo\nthree\nfour\nfive"

    @Test func changesToDifferentLinesMergeCleanly() {
        let mine = "ONE\ntwo\nthree\nfour\nfive"
        let theirs = "one\ntwo\nthree\nfour\nFIVE"
        #expect(NotesMerge.merge(base: base, mine: mine, theirs: theirs) == "ONE\ntwo\nthree\nfour\nFIVE")
    }

    @Test func adjacentLinesAreNotAConflict() {
        let merged = NotesMerge.merge(
            base: base, mine: "one\nTWO\nthree\nfour\nfive", theirs: "one\ntwo\nTHREE\nfour\nfive")
        #expect(merged == "one\nTWO\nTHREE\nfour\nfive")
    }

    @Test func overlappingChangesKeepBothMineFirst() {
        let merged = NotesMerge.merge(
            base: base, mine: "one\nmine\nthree\nfour\nfive", theirs: "one\ntheirs\nthree\nfour\nfive")
        #expect(merged == "one\nmine\n\ntheirs\nthree\nfour\nfive")
    }

    @Test func theSameChangeOnBothSidesAppearsOnce() {
        let edited = "one\nsame\nthree\nfour\nfive"
        #expect(NotesMerge.merge(base: base, mine: edited, theirs: edited) == edited)
    }

    @Test func insertionsAtTheSamePlaceKeepBoth() {
        let merged = NotesMerge.merge(base: "a\nb", mine: "a\nmine\nb", theirs: "a\ntheirs\nb")
        #expect(merged == "a\nmine\n\ntheirs\nb")
    }

    @Test func oneSideUnchangedTakesTheOther() {
        #expect(NotesMerge.merge(base: base, mine: base, theirs: "x") == "x")
        #expect(NotesMerge.merge(base: base, mine: "x", theirs: base) == "x")
    }

    @Test func aCardBlockIsNeverSplitBetweenSides() {
        let card = "```card id=aa11\nfront\n---\nback\n```"
        let base = "intro\n\(card)\noutro"
        let mine = "intro\n```card id=aa11\nFRONT mine\n---\nback\n```\noutro"
        let theirs = "intro\n```card id=aa11\nfront\n---\nBACK theirs\n```\noutro"
        let merged = NotesMerge.merge(base: base, mine: mine, theirs: theirs)
        #expect(
            merged
                == "intro\n```card id=aa11\nFRONT mine\n---\nback\n```\n\n```card id=aa11\nfront\n---\nBACK theirs\n```\noutro"
        )
        #expect(CardFormat.parse(merged).count == 2)
    }

    @Test func editsOutsideACardMergeAroundIt() {
        let card = "```card id=aa11\nfront\n---\nback\n```"
        let merged = NotesMerge.merge(
            base: "top\n\(card)\nbottom", mine: "TOP\n\(card)\nbottom", theirs: "top\n\(card)\nBOTTOM")
        #expect(merged == "TOP\n\(card)\nBOTTOM")
    }
}
