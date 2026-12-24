import DesignKit
import Foundation
import Observation
import ReadingCore

/// One review run. The queue is fixed when the run starts and survives
/// detours to the notes. A rating is written to the library at once (so a
/// kill loses nothing); the library holds the newest one back from the
/// server until the next rating, the end of the run or the background, so
/// Undo can take it back and restore the card's schedule (docs/sync.md).
@MainActor
@Observable
public final class ReviewModel {
    typealias Grade = ReadingCore.Rating

    private struct Step {
        let card: Card
        let kind: Kind
        enum Kind { case rated(Grade, RatingReceipt?), skipped }
    }

    public let queue: ReviewQueue
    private let library: Library
    public private(set) var remaining: [Card]
    public private(set) var isRevealed = false
    public private(set) var reviewedCount = 0
    /// How many cards got each grade this run, for the summary.
    public private(set) var gradeCounts: [DesignKit.Rating: Int] = [:]
    public let totalCount: Int
    /// The iPhone's sheet over the card.
    public var showsNotesSheet = false
    /// The Mac's "End this review?" is showing.
    var isConfirmingEnd = false
    /// The Mac: the notes the card comes from, open around it.
    private(set) var notes: CardNotes?
    /// A card's schedule was changed by a rating here.
    @ObservationIgnored var onRated: ((String) -> Void)?
    private var lastStep: Step?

    /// The card's place in its item's notes. It stays on the card it was
    /// opened from, whatever happens to the queue meanwhile.
    struct CardNotes: Equatable {
        let itemId: String
        let cardId: String
        /// Opened to change the card: the caret goes to its question.
        let isEditing: Bool
        /// On the way back to the card.
        var isClosing = false
    }

    public init(queue: ReviewQueue, library: Library) {
        self.queue = queue
        self.library = library
        remaining = queue.cards
        totalCount = queue.cards.count
    }

    public var againCount: Int { gradeCounts[.again, default: 0] }
    public var current: Card? { remaining.first }
    public var isFinished: Bool { remaining.isEmpty }
    public var canUndo: Bool { lastStep != nil }
    public var canSkip: Bool { remaining.count > 1 }
    public var position: Int { min(reviewedCount + 1, max(totalCount, 1)) }

    /// The page's title: what this run is going through.
    public var title: String {
        switch queue.scope {
        case .due: "Reviewing due cards"
        case .new: "Reviewing new cards"
        case .item(let itemId):
            "Reviewing \(library.items.first { $0.id == itemId }?.displayTitle ?? "an item")"
        }
    }

    /// The faint line beside the title.
    public var countLine: String {
        if isFinished { return totalCount == 1 ? "1 card" : "\(totalCount) cards" }
        return "\(remaining.count) left"
    }

    #if DEBUG
        /// Screenshots: put one card first.
        func moveToFront(_ cardId: String) {
            guard let index = remaining.firstIndex(where: { $0.id == cardId }) else { return }
            remaining.insert(remaining.remove(at: index), at: 0)
        }
    #endif

    public func itemTitle(for card: Card) -> String {
        card.itemId.flatMap { id in library.items.first { $0.id == id }?.displayTitle } ?? ""
    }

    /// The card as the library has it now: an edit made during a detour to the notes shows.
    public var currentText: (front: String, back: String)? {
        guard let card = current else { return nil }
        let live = library.cards.first { $0.id == card.id } ?? card
        return (live.front, live.back)
    }

    /// Where the card's item lives, for its favicon.
    func faviconSource(for card: Card) -> (url: String, stored: String?)? {
        card.itemId.flatMap { id in library.items.first { $0.id == id } }.map { ($0.url, $0.faviconUrl) }
    }

    /// The card after the current one, as the deck shows it beneath.
    var upcoming: (front: String, back: String, itemTitle: String)? {
        guard remaining.count > 1 else { return nil }
        let card = remaining[1]
        let live = library.cards.first { $0.id == card.id } ?? card
        return (live.front, live.back, itemTitle(for: card))
    }

    /// "10m", "1d", "4d": when the card would come back for each grade.
    func interval(_ grade: Grade) -> String? {
        guard let card = current, queue.affectsSchedule else { return nil }
        let now = Date()
        return Self.label(SRS.schedule(card.srs, grade, now: now).due.timeIntervalSince(now))
    }

    static func label(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        if minutes < 60 { return "\(minutes)m" }
        let hours = Int((Double(minutes) / 60).rounded())
        if hours < 24 { return "\(hours)h" }
        let days = Int((Double(hours) / 24).rounded())
        if days < 60 { return "\(days)d" }
        if days < 365 { return "\(Int((Double(days) / 30).rounded()))mo" }
        return String(format: "%.1fy", Double(days) / 365)
    }

    /// What the summary says about what comes next: "12 more due later today",
    /// else when the nearest card is due. Nil when nothing is scheduled.
    public var nextDueLine: String? {
        Self.nextDueLine(dueDates: library.cards.map(\.due), now: Date(), calendar: .current)
    }

    static func nextDueLine(dueDates: [Date], now: Date, calendar: Calendar) -> String? {
        let upcoming = dueDates.filter { $0 > now }.sorted()
        guard let nearest = upcoming.first else { return nil }
        let today = upcoming.filter { calendar.isDate($0, inSameDayAs: now) }.count
        if today > 0 { return today == 1 ? "1 more due later today" : "\(today) more due later today" }
        let days =
            calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: nearest)
            ).day ?? 1
        let tomorrow = upcoming.filter { calendar.isDate($0, inSameDayAs: nearest) }.count
        let cards = tomorrow == 1 ? "Next card" : "Next cards"
        if days <= 1 { return "\(cards) due tomorrow" }
        return "\(cards) due in \(days) days"
    }

    // MARK: Actions

    public func reveal() {
        guard current != nil, !isRevealed else { return }
        isRevealed = true
        Haptics.flip()
        Sounds.shared.cardRevealed()
    }

    /// Turns the card back to its question, to try it again before rating.
    public func hide() { isRevealed = false }

    func rate(_ grade: Grade) {
        guard let card = remaining.first, isRevealed else { return }
        flushPending()
        remaining.removeFirst()
        let receipt = library.rate(
            cardId: card.id, rating: grade, affectsSchedule: queue.affectsSchedule, hold: true)
        lastStep = Step(card: card, kind: .rated(grade, receipt))
        reviewedCount += 1
        gradeCounts[grade.designGrade, default: 0] += 1
        if queue.affectsSchedule { onRated?(card.id) }
        isRevealed = false
        Haptics.rated(grade.designGrade)
        Sounds.shared.cardRated(step: grade.step)
        if remaining.isEmpty {
            flushPending()
            finishedSounds()
        }
    }

    public func skip() {
        guard canSkip, let card = remaining.first else { return }
        flushPending()
        remaining.removeFirst()
        remaining.append(card)
        lastStep = Step(card: card, kind: .skipped)
        isRevealed = false
        Sounds.shared.cardSkipped()
    }

    /// Takes back the last rating or skip: the card returns to the top, unrevealed.
    public func undo() {
        guard let step = lastStep else { return }
        lastStep = nil
        switch step.kind {
        case .rated(let grade, let receipt):
            if let receipt { library.undoRating(receipt) }
            remaining.insert(step.card, at: 0)
            reviewedCount -= 1
            gradeCounts[grade.designGrade, default: 1] -= 1
        case .skipped:
            if let index = remaining.lastIndex(where: { $0.id == step.card.id }) {
                remaining.remove(at: index)
                remaining.insert(step.card, at: 0)
            }
        }
        isRevealed = false
    }

    // MARK: Notes

    func openNotes(editing: Bool = false) {
        guard notes == nil, let card = current, let itemId = card.itemId else { return }
        notes = CardNotes(itemId: itemId, cardId: card.id, isEditing: editing)
    }

    /// Asks for the card back; the page calls `notesClosed` once it is.
    func closeNotes() { notes?.isClosing = true }

    func toggleNotes() { if notes == nil { openNotes() } else { closeNotes() } }

    /// The notes showed the answer, so the card has too.
    func answerSeenInNotes() { isRevealed = true }

    /// Cards whose block was deleted in the notes leave the queue.
    func dropDeletedCards() {
        let first = current?.id
        let existing = Set(library.cards.map(\.id))
        remaining.removeAll { !existing.contains($0.id) }
        if current?.id != first { isRevealed = false }
        // Undo would bring back a card that no longer exists.
        if let step = lastStep, !existing.contains(step.card.id) {
            flushPending()
            lastStep = nil
        }
    }

    func notesClosed() { notes = nil }

    /// Another window rated a card this run was going to ask.
    func cardRatedElsewhere(_ cardId: String) {
        guard queue.affectsSchedule, let index = remaining.firstIndex(where: { $0.id == cardId }) else { return }
        remaining.remove(at: index)
        if index == 0 { isRevealed = false }
        if remaining.isEmpty { flushPending() }
    }

    /// An item was deleted mid-run: its cards leave the queue.
    func drop(itemId: String) {
        if notes?.itemId == itemId { notes = nil }
        if current?.itemId == itemId { isRevealed = false }
        remaining.removeAll { $0.itemId == itemId }
        flushPending()
        lastStep = nil
    }

    /// Lets the newest rating go to the server (it can no longer be
    /// undone). Called when the next card is rated, when the run ends and
    /// when the app goes to the background.
    public func flushPending() {
        guard case .rated(_, let receipt?)? = lastStep?.kind else { return }
        library.release(receipt)
        lastStep = nil
    }

    public func finish() { flushPending() }

    #if DEBUG
        /// A finished run with made-up counts, to shoot the summary.
        func debugFinish() {
            remaining = []
            reviewedCount = 14
            gradeCounts = [.again: 2, .hard: 3, .good: 7, .easy: 2]
        }
    #endif

    /// The success haptic lands as the summary appears, just after the last
    /// card's own tap, so the two read as separate moments.
    private func finishedSounds() {
        Sounds.shared.queueFinished()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            Haptics.finished()
        }
    }
}

extension ReadingCore.Rating {
    var designGrade: DesignKit.Rating { DesignKit.Rating(rawValue: rawValue) ?? .good }
    var step: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

extension DesignKit.Rating {
    var grade: ReadingCore.Rating { ReadingCore.Rating(rawValue: rawValue) ?? .good }
}
