import SwiftUI

public enum ListGroupBy: String, CaseIterable, Sendable { case day, none }
public enum ListSortBy: String, CaseIterable, Sendable { case createdDesc, createdAsc, updatedDesc, updatedAsc }

private struct OptionMenu<Value: Hashable>: View {
    let tooltip: String
    let icon: TablerIcon
    let options: [(value: Value, label: String, icon: TablerIcon)]
    @Binding var value: Value

    var body: some View {
        Menu {
            Picker(tooltip, selection: $value) {
                ForEach(options.indices, id: \.self) { index in
                    MenuLabel(options[index].label, options[index].icon).tag(options[index].value)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Icon(icon)
        }
        .menuStyle(.button)
        .buttonStyle(.kit(.ghost, .iconSm))
        .menuIndicator(.hidden)
        .fixedSize()
        .tooltip(tooltip)
        .accessibilityLabel(tooltip)
    }
}

/// The view options of a list: show-read toggle, group, sort and density.
/// On the Mac they are a row of icon buttons under the search bar; on iPhone
/// one menu button with a section for each. Values and writes come from the
/// caller.
public struct ListViewOptions: View {
    @Binding var showRead: Bool
    @Binding var groupBy: ListGroupBy
    @Binding var sortBy: ListSortBy
    @Binding var density: ItemRowDensity

    public init(
        showRead: Binding<Bool>, groupBy: Binding<ListGroupBy>, sortBy: Binding<ListSortBy>,
        density: Binding<ItemRowDensity>
    ) {
        _showRead = showRead
        _groupBy = groupBy
        _sortBy = sortBy
        _density = density
    }

    private static let groupOptions: [(ListGroupBy, String, TablerIcon)] = [
        (.day, "By date", .calendar), (.none, "No groups", .circleOff),
    ]
    private static let sortOptions: [(ListSortBy, String, TablerIcon)] = [
        (.createdDesc, "Newest first", .sortDescending), (.createdAsc, "Oldest first", .sortAscending),
        (.updatedDesc, "Recently updated", .sortDescending), (.updatedAsc, "Least recently updated", .sortAscending),
    ]
    private static let densityOptions: [(ItemRowDensity, String, TablerIcon)] = [
        (.compact, "Compact", .layoutList), (.comfortable, "Comfortable", .layoutRows),
        (.preview, "Preview", .listDetails),
    ]

    public var body: some View {
        if Theme.isPhone { phoneMenu } else { macRow }
    }

    private var macRow: some View {
        HStack(spacing: 2) {
            Button(action: { showRead.toggle() }) { Icon(showRead ? .eye : .eyeOff) }
                .buttonStyle(.kit(.ghost, .iconSm))
                .background(showRead ? Theme.fg(0.05) : .clear, in: Theme.controlShape)
                .foregroundStyle(showRead ? Theme.foreground : Theme.mutedForeground)
                .tooltip(showRead ? "Hide read items" : "Show read items")
                .accessibilityLabel(showRead ? "Hide read items" : "Show read items")
            OptionMenu(tooltip: "Group", icon: .layoutList, options: Self.groupOptions, value: $groupBy)
            OptionMenu(tooltip: "Sort", icon: .arrowsSort, options: Self.sortOptions, value: $sortBy)
            OptionMenu(tooltip: "Density", icon: .listDetails, options: Self.densityOptions, value: $density)
        }
    }

    private var phoneMenu: some View {
        Menu {
            Toggle(isOn: $showRead) { MenuLabel("Show read items", .eye) }
            Picker("Group", selection: $groupBy) {
                ForEach(Self.groupOptions, id: \.0) { MenuLabel($0.1, $0.2).tag($0.0) }
            }
            Picker("Sort", selection: $sortBy) {
                ForEach(Self.sortOptions, id: \.0) { MenuLabel($0.1, $0.2).tag($0.0) }
            }
            Picker("Density", selection: $density) {
                ForEach(Self.densityOptions, id: \.0) { MenuLabel($0.1, $0.2).tag($0.0) }
            }
        } label: {
            Icon(.arrowsSort)
        }
        .buttonStyle(.kit(.ghost, .iconMd))
        .accessibilityLabel("List options")
    }
}
