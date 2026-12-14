import Foundation
import GRDB

/// A card's place in the schedule (lib/srs.ts).
public enum CardState: String, Codable, Sendable, CaseIterable {
    case new, learning, review, relearning
}

public enum Rating: String, Codable, Sendable, CaseIterable {
    case again, hard, good, easy
}

/// The scheduling fields on a card, as the server keeps them.
public struct SrsState: Equatable, Sendable {
    public var state: CardState
    public var interval: Int
    public var easeFactor: Double
    public var reps: Int
    public var lapses: Int
    public var due: Date

    public init(state: CardState, interval: Int, easeFactor: Double, reps: Int, lapses: Int, due: Date) {
        self.state = state
        self.interval = interval
        self.easeFactor = easeFactor
        self.reps = reps
        self.lapses = lapses
        self.due = due
    }
}

/// A flashcard and its review schedule. Front and back come from the card
/// block in the item's notes; the schedule changes only when it is rated.
public struct Card: Identifiable, Hashable, Codable, Sendable, FetchableRecord, PersistableRecord {
    public let id: String
    public var itemId: String?
    public var front: String
    public var back: String
    public var state: CardState
    public var due: Date
    public var interval: Int
    public var easeFactor: Double
    public var reps: Int
    public var lapses: Int
    public var lastReviewedAt: Date?
    public var createdAt: Date
    public var updatedAt: Date

    public static let databaseTableName = "card"
    public static let databaseDateEncodingStrategy = DatabaseDateEncodingStrategy.custom { date in
        Timestamps.format(date)
    }
    public static let databaseDateDecodingStrategy = DatabaseDateDecodingStrategy.custom { value in
        String.fromDatabaseValue(value).flatMap(Timestamps.parse)
    }

    public init(
        id: String, itemId: String?, front: String, back: String, state: CardState = .new, due: Date,
        interval: Int = 0, easeFactor: Double = 2.5, reps: Int = 0, lapses: Int = 0, lastReviewedAt: Date? = nil,
        createdAt: Date, updatedAt: Date
    ) {
        self.id = id
        self.itemId = itemId
        self.front = front
        self.back = back
        self.state = state
        self.due = due
        self.interval = interval
        self.easeFactor = easeFactor
        self.reps = reps
        self.lapses = lapses
        self.lastReviewedAt = lastReviewedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var srs: SrsState {
        get { SrsState(state: state, interval: interval, easeFactor: easeFactor, reps: reps, lapses: lapses, due: due) }
        set {
            state = newValue.state
            interval = newValue.interval
            easeFactor = newValue.easeFactor
            reps = newValue.reps
            lapses = newValue.lapses
            due = newValue.due
        }
    }
}
