import DesignKit
import Foundation
import Observation
import ReadingCore

/// One review run. The queue is fixed when the run starts and survives
/// detours to the notes. A rating is written to the library one step late,
/// when the next card is rated or the run ends, so Undo can take the last
/// one back without the server ever having seen it.
@MainActor
@Observable
public final class ReviewModel {
    typealias Grade = ReadingCore.Rating

    private struct Step {
        let card: Card
        let kind: Kind
        enum Kind { case rated(Grade), skipped }
    }

    public let queue: ReviewQueue
    private let library: Library
    public private(set) var remaining: [Card]
    public private(set) var isRevealed = false
    public private(set) var reviewedCount = 0
    public private(set) var againCount = 0
    public let totalCount: Int
    /// The Mac's split: notes beside the card.
    public var showsNotes = false
    /// The iPhone's sheet over the card.
    public var showsNotesSheet = false
    private var lastStep: Step?
    private var pending: (card: Card, grade: Grade)?
    private var rated: Set<String> = []

    public init(queue: ReviewQueue, library: Library) {
        self.queue = queue
        self.library = library
        remaining = queue.cards
        totalCount = queue.cards.count
    }

    public var current: Card? { remaining.first }
    public var isFinished: Bool { remaining.isEmpty }
    public var canUndo: Bool { lastStep != nil }
    public var canSkip: Bool { remaining.count > 1 }
    public var position: Int { min(reviewedCount + 1, max(totalCount, 1)) }

    public func itemTitle(for card: Card) -> String {
        card.itemId.flatMap { id in library.items.first { $0.id == id }?.displayTitle } ?? ""
    }

    /// The card as the library has it now: an edit made during a detour to the notes shows.
    public var currentText: (front: String, back: String)? {
        guard let card = current else { return nil }
        let live = library.cards.first { $0.id == card.id } ?? card
        return (live.front, live.back)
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

    // MARK: Actions

    public func reveal() {
        guard current != nil, !isRevealed else { return }
        isRevealed = true
        Haptics.flip()
        Sounds.shared.cardRevealed()
    }

    func rate(_ grade: Grade) {
        guard let card = remaining.first, isRevealed else { return }
        flushPending()
        remaining.removeFirst()
        pending = (card, grade)
        lastStep = Step(card: card, kind: .rated(grade))
        reviewedCount += 1
        if grade == .again { againCount += 1 }
        isRevealed = false
        Haptics.rated(grade.designGrade)
        Sounds.shared.cardRated(step: grade.step)
        if remaining.isEmpty { finishedSounds() }
    }

    public func skip() {
        guard canSkip, let card = remaining.first else { return }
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
        case .rated(let grade):
            pending = nil
            remaining.insert(step.card, at: 0)
            reviewedCount -= 1
            if grade == .again { againCount -= 1 }
        case .skipped:
            if let index = remaining.lastIndex(where: { $0.id == step.card.id }) {
                remaining.remove(at: index)
                remaining.insert(step.card, at: 0)
            }
        }
        isRevealed = false
        Haptics.toggled()
    }

    /// An item was deleted mid-run: its cards leave the queue.
    func drop(itemId: String) {
        remaining.removeAll { $0.itemId == itemId }
        if pending?.card.itemId == itemId { pending = nil }
        lastStep = nil
    }

    /// Writes the held rating. Called when the next card is rated, when the
    /// run ends and when the app goes to the background.
    public func flushPending() {
        guard let held = pending else { return }
        pending = nil
        rated.insert(held.card.id)
        library.rate(cardId: held.card.id, rating: held.grade, affectsSchedule: queue.affectsSchedule)
    }

    public func finish() { flushPending() }

    private func finishedSounds() {
        Haptics.finished()
        Sounds.shared.queueFinished()
    }
}

extension ReadingCore.Rating {
    var designGrade: DesignKit.Rating { DesignKit.Rating(rawValue: rawValue) ?? .good }
    var step: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

extension DesignKit.Rating {
    var grade: ReadingCore.Rating { ReadingCore.Rating(rawValue: rawValue) ?? .good }
}
