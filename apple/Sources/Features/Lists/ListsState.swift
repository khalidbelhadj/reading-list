import Foundation
import Observation

/// What every window shares about lists and groups: which groups are folded,
/// and the row being dragged onto a list.
@MainActor
@Observable
public final class ListsState {
    /// Mac: the item or list picked up from a row, while it is dragged.
    var draggedId: String?

    /// The folded groups, kept on this device: folding is about this screen, not the library.
    private var folded: Set<String> {
        didSet { defaults.set(folded.sorted(), forKey: Self.key) }
    }
    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "foldedGroups"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        folded = Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    func isFolded(_ group: String) -> Bool { folded.contains(group) }

    func fold(_ group: String, _ isFolded: Bool) {
        if isFolded { folded.insert(group) } else { folded.remove(group) }
    }
}
