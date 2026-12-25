import DesignKit
import Foundation
import Observation

/// Something that shows as one thing in place of its source, and that the caret steps over as over
/// one character: a typeset formula or a link to an item.
struct EditorAtom: Equatable {
    var range: NSRange
    var isEquation = false
}

extension EditorEngine {
    /// The atom with `location` inside it. An equation is a block of its own, so its edges count too.
    func closedAtom(at location: Int) -> EditorAtom? {
        if let formula = closedFormula(at: location) {
            return EditorAtom(range: formula.range, isEquation: formula.isEquation)
        }
        guard let link = itemLink(at: location), link.range.location < location else { return nil }
        return EditorAtom(range: link.range)
    }

    /// The atom in the line that ends (or starts) right at the caret.
    func closedAtom(beside location: Int, before: Bool) -> EditorAtom? {
        let range =
            closedInline(beside: location, before: before)?.range
            ?? itemLink(at: before ? location - 1 : location)?.range
        return range.map { EditorAtom(range: $0) }
    }

    /// The atom that is exactly what is selected.
    var selectedAtom: EditorAtom? {
        if let formula = selectedFormula { return EditorAtom(range: formula.range, isEquation: formula.isEquation) }
        return selectedItemLink.map { EditorAtom(range: $0.range) }
    }

    // MARK: Links to items

    /// The link whose source holds the character at `index`.
    private func itemLink(at index: Int) -> (range: NSRange, pill: ItemPill)? {
        guard let host, index >= 0, index < host.storage.length else { return nil }
        var range = NSRange()
        let all = NSRange(location: 0, length: host.storage.length)
        guard
            let pill = host.storage.attribute(.itemPill, at: index, longestEffectiveRange: &range, in: all) as? ItemPill
        else { return nil }
        return (range, pill)
    }

    var selectedItemLink: (range: NSRange, pill: ItemPill)? {
        guard let selection = host?.selection, selection.length > 0, let link = itemLink(at: selection.location),
            link.range == selection
        else { return nil }
        return link
    }

    /// Return on a selected link opens its item.
    func openSelectedItem() -> Bool {
        guard let link = selectedItemLink, let itemLinks else { return false }
        itemLinks.open(link.pill.id)
        return true
    }

    /// Keeps the links showing their items as they are: watches the ones the note links to, and
    /// fetches the icons that are not in memory yet.
    func watchItems() {
        guard let itemLinks else { return }
        let pills = itemPills()
        let ids = Set(pills.map(\.pill.id))
        loadIcons(of: pills.compactMap(\.pill.target))
        guard ids != watchedItems else { return }
        watchedItems = ids
        itemWatch += 1
        let watch = itemWatch
        guard !ids.isEmpty else { return }
        withObservationTracking {
            for id in ids { _ = itemLinks.target(id) }
        } onChange: { [weak self] in
            // Told before the change is made.
            Task { @MainActor in self?.itemsChanged(watch) }
        }
    }

    private func itemsChanged(_ watch: Int) {
        guard watch == itemWatch, let itemLinks else { return }
        let changed = itemPills().filter { $0.pill.target != itemLinks.target($0.pill.id) }
        restyleAtoms(changed.map(\.range))
        // A watch tells once.
        watchedItems = []
        watchItems()
    }

    private func itemPills() -> [(range: NSRange, pill: ItemPill)] {
        guard let host else { return [] }
        var found: [(range: NSRange, pill: ItemPill)] = []
        let all = NSRange(location: 0, length: host.storage.length)
        host.storage.enumerateAttribute(.itemPill, in: all) { value, range, _ in
            if let pill = value as? ItemPill { found.append((range, pill)) }
        }
        return found
    }

    private func loadIcons(of targets: [ItemLinkTarget]) {
        for sources in Set(targets.map(\.faviconURLs)) where InlineIcon.needsFavicon(sources) {
            guard askedIcons.insert(sources).inserted else { continue }
            Task { [weak self] in
                guard await InlineIcon.loadFavicon(sources), let self else { return }
                for (range, pill) in itemPills() where pill.target?.faviconURLs == sources {
                    host?.invalidateLayout(range)
                }
            }
        }
    }
}
