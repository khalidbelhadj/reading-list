import Foundation
import Observation

/// What the screens share about lists and groups: which groups are folded,
/// the item whose lists are being chosen, and what is being dragged.
@MainActor
@Observable
public final class ListsState {
    /// The item the list picker is open for.
    var choosingFor: String?
    /// iPhone: the "Reorder lists" sheet is open.
    var isReordering = false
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
