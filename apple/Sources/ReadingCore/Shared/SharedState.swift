import Foundation

/// The few values the app, its widgets and its intents share through the App
/// Group's defaults: which user's database file to read, and the review
/// widget's "answer shown" flag. Everything else is in the database.
public struct SharedState: @unchecked Sendable {
    // UserDefaults is thread-safe; the checker cannot see that.
    private let defaults: UserDefaults

    private static let userKey = "widgets.currentUserId"
    private static let revealedKey = "widgets.revealedCardId"

    /// The App Group the database, these defaults and widget caches live in.
    public static let appGroup = LocalStore.appGroup

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// The real one: the App Group's defaults (the standard ones when there
    /// is no container, as in tests and unsigned builds).
    public static let app = SharedState(
        defaults: UserDefaults(suiteName: LocalStore.appGroup) ?? .standard)

    /// The signed-in user, written by the app when a library opens and
    /// cleared on sign-out. Widgets find the database file with it.
    public var currentUserId: String? {
        get { defaults.string(forKey: Self.userKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.userKey) }
    }

    /// The card whose answer the review widget is showing, if any.
    public var revealedCardId: String? {
        get { defaults.string(forKey: Self.revealedKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.revealedKey) }
    }
}
