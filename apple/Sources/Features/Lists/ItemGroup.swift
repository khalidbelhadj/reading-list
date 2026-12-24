import DesignKit
import Foundation
import ReadingCore
import SwiftUI

/// A run of items under one header: a date, a list, the items in no list,
/// or everything when nothing groups them.
struct ItemGroup: Identifiable {
    enum Kind { case date, list(Item), unlisted, everything }

    let id: String
    let title: String
    let kind: Kind
    let items: [Item]

    var list: Item? { if case .list(let list) = kind { list } else { nil } }

    /// A row's own id: an item in two lists is shown twice.
    func rowId(_ item: Item) -> String { list == nil ? item.id : "\(id)/\(item.id)" }
}

/// Where items are listed: the sidebar (the panel on iPhone) or a page. Each
/// groups, sorts and folds its own way.
enum ListPlace: String {
    case sidebar, page

    var settings: WritableKeyPath<ReadingCore.Settings, ReadingCore.Settings.ListOptions> {
        switch self {
        case .sidebar: \.sidebar
        case .page: \.page
        }
    }
}

extension AppModel {
    /// `items` under the headers the place's options ask for. `everything` titles the
    /// one group there is without any.
    func groups(of items: [Item], in place: ListPlace, everything: String) -> [ItemGroup] {
        guard let library else { return [] }
        let options = listOptions(in: place)
        switch options.groupBy {
        case .none:
            return [ItemGroup(id: "everything", title: everything, kind: .everything, items: items)]
        case .day:
            return DateGroup.sections(of: items, key: options.sortBy.key, now: Date()).map {
                ItemGroup(id: "date-\($0.group.key)", title: $0.group.label, kind: .date, items: $0.items)
            }
        case .list:
            return ListSection.sections(of: items, lists: library.lists, members: library.listMembers).map {
                guard let list = $0.list else {
                    return ItemGroup(id: "no-list", title: "No list", kind: .unlisted, items: $0.items)
                }
                return ItemGroup(id: "list-\(list.id)", title: list.displayTitle, kind: .list(list), items: $0.items)
            }
        }
    }

    func isExpanded(_ group: String, in place: ListPlace) -> Bool { !lists.isFolded("\(place.rawValue).\(group)") }

    func expanded(_ group: String, in place: ListPlace) -> Binding<Bool> {
        Binding(
            get: { self.isExpanded(group, in: place) },
            set: { self.lists.fold("\(place.rawValue).\(group)", !$0) })
    }

    /// The copy of an item whose highlight slides with the selection: the one
    /// in its first list, as one highlight cannot be in two places.
    func isFirstCopy(_ item: Item, in group: ItemGroup) -> Bool {
        guard let list = group.list else { return true }
        return library?.lists(of: item.id).first?.id == list.id
    }
}

extension Item {
    /// A list's dot; nil for an item, which has a favicon.
    var dot: Color? { listColor.map { Theme.listColor($0.rawValue) } }
}

/// An item's favicon, or a list's dot, at the same size.
struct ItemIcon: View {
    let item: Item
    let size: CGFloat

    var body: some View {
        if let dot = item.dot {
            ListDot(dot, size: size)
        } else {
            Favicon(url: item.url, storedFaviconURL: item.faviconUrl, size: size)
        }
    }
}
