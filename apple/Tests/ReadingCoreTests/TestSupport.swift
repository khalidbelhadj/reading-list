import Foundation
import Testing

@testable import ReadingCore

enum Fixtures {
    static func data(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    static func load<T: Decodable>(_ name: String, as type: T.Type = T.self) throws -> T {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let raw = try decoder.singleValueContainer().decode(String.self)
            return try #require(Timestamps.parse(raw))
        }
        return try decoder.decode(T.self, from: data(name))
    }

    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }()
}

/// A clock the tests move by hand.
final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current = Date(timeIntervalSince1970: 1_800_000_000)
    var date: Date {
        lock.withLock { current }
    }
    func advance(_ seconds: TimeInterval = 1) {
        lock.withLock { current = current.addingTimeInterval(seconds) }
    }
    var now: @Sendable () -> Date { { [self] in date } }
}

extension Item {
    static func sample(id: String, title: String = "", createdAt: Date = Date(timeIntervalSince1970: 1_700_000_000))
        -> Item
    {
        Item(id: id, title: title, url: "https://example.com/\(id)", createdAt: createdAt, updatedAt: createdAt)
    }
}

extension Card {
    static func sample(id: String, itemId: String?, due: Date = Date(timeIntervalSince1970: 1_700_000_000)) -> Card {
        Card(
            id: id, itemId: itemId, front: "f", back: "b", state: .review, due: due, interval: 1, reps: 1,
            createdAt: due, updatedAt: due)
    }
}
