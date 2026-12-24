import DesignKit
import ReadingCore
import SwiftUI

/// Group by, Sort by and Show read items for one place, as menu entries.
struct ListOptionsItems: View {
    let model: AppModel
    let place: ListPlace

    private typealias AppSettings = ReadingCore.Settings

    private func option<Value>(_ keyPath: WritableKeyPath<AppSettings.ListOptions, Value>) -> Binding<Value> {
        let path = place.settings.appending(path: keyPath)
        return Binding(
            get: { model.listOptions(in: place)[keyPath: keyPath] },
            set: { value in model.library?.updateSettings { $0[keyPath: path] = value } })
    }

    var body: some View {
        Picker(selection: option(\.groupBy)) {
            MenuLabel("Date", .calendar).tag(AppSettings.GroupBy.day)
            MenuLabel("List", .listDetails).tag(AppSettings.GroupBy.list)
            MenuLabel("Nothing", .list).tag(AppSettings.GroupBy.none)
        } label: {
            MenuLabel("Group by", .layoutList)
        }
        // Named submenus: the iPhone would lay the choices out with nothing to say what they set.
        .pickerStyle(.menu)
        Picker(selection: option(\.sortBy)) {
            Text("Newest first").tag(AppSettings.SortBy.createdDescending)
            Text("Oldest first").tag(AppSettings.SortBy.createdAscending)
            Text("Recently updated").tag(AppSettings.SortBy.updatedDescending)
            Text("Least recently updated").tag(AppSettings.SortBy.updatedAscending)
        } label: {
            MenuLabel("Sort by", .arrowsSort)
        }
        .pickerStyle(.menu)
        Toggle(isOn: option(\.showRead)) { MenuLabel("Show read items", .circleCheck) }
    }
}

/// The button beside a list's search that says how the list is shown: round
/// glass in a bottom bar, a quiet icon in the Mac's title bar.
struct ListOptionsMenu: View {
    let model: AppModel
    let place: ListPlace

    var body: some View {
        menu
            .accessibilityLabel("Group and sort")
            .help("Group and sort")
    }

    @ViewBuilder
    private var menu: some View {
        if Theme.isPhone || place == .sidebar {
            WindowMenu {
                items
            } label: {
                // On the Mac, as tall as the search field beside it.
                RoundGlassLabel(.arrowsSort, diameter: Theme.isPhone ? Theme.roundButtonSize : 28)
            }
            .buttonStyle(.plain)
        } else {
            WindowMenu {
                items
            } label: {
                Icon(.arrowsSort)
            }
            // The ghost icon button: it answers the pointer before the click.
            .buttonStyle(.kit(.ghost, .iconMd))
        }
    }

    @ViewBuilder
    private var items: some View {
        ListOptionsItems(model: model, place: place)
        Divider()
        Button {
            model.newList()
        } label: {
            MenuLabel("New list", .plus)
        }
        #if os(iOS)
            if (model.library?.lists.count ?? 0) > 1 {
                Button {
                    model.isReorderingLists = true
                } label: {
                    MenuLabel("Reorder lists", .arrowsSort)
                }
            }
        #endif
    }
}
