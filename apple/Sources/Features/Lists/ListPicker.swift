import DesignKit
import ReadingCore
import SwiftUI

#if os(macOS)
    /// Choosing an item's lists on the Mac: the palette's panel over the
    /// window. Type to find one, Return or a click ticks it, an unknown name
    /// makes a new list. It stays open for more; Escape closes it.
    struct ListPicker: View {
        let model: AppModel
        let itemIds: [String]
        @State private var query = ""
        @State private var selection = 0

        var body: some View {
            ZStack(alignment: .top) {
                DismissLayer { close() }
                PalettePanel(
                    query: $query, mode: .items, placeholder: "Find a list, or name a new one",
                    sections: [
                        PaletteSection(
                            id: "lists", title: subject.map { "Lists for \($0)" },
                            rows: model.listPickerRows(for: itemIds, query: query))
                    ],
                    selection: $selection, emptyText: "No lists yet. Type a name to make one.",
                    onPick: { pick($0) }, onDismiss: { close() }
                )
                .padding(.top, 72)
                .padding(.horizontal, 24)
            }
            .onChange(of: query) { selection = 0 }
            .onExitCommand { close() }
        }

        private var subject: String? { model.subject(of: itemIds) }

        private func pick(_ id: String) {
            model.pickList(id, for: itemIds, query: query)
            query = ""
        }

        private func close() { model.choosingListsFor = [] }
    }
#else
    /// The top of a lists sheet: what it is, about which item, and Done.
    private struct SheetHeader: View {
        let title: String
        var detail: String?
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).textStyle(.heading, .semibold)
                    if let detail {
                        Text(detail).textStyle(.small).foregroundStyle(Theme.mutedForeground).lineLimit(1)
                    }
                }
                Spacer()
                // Its word, not its padding, lines up with the edge.
                Button("Done") { dismiss() }.buttonStyle(.kit(.ghost, .lg)).padding(.trailing, -20)
            }
        }
    }

    /// Choosing an item's lists on iPhone: a sheet of ticks with a field that finds or makes one.
    struct ListPicker: View {
        let model: AppModel
        let itemIds: [String]
        @State private var query = ""

        var body: some View {
            let rows = model.listPickerRows(for: itemIds, query: query)
            VStack(spacing: 12) {
                SheetHeader(title: "Lists", detail: subject)
                SearchField(text: $query, placeholder: "Find a list, or name a new one") {
                    if let first = rows.first { pick(first.id) }
                }
                ScrollView {
                    VStack(spacing: 0) {
                        if rows.isEmpty {
                            Text("No lists yet. Type a name to make one.")
                                .textStyle(.body)
                                .foregroundStyle(Theme.mutedForeground)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 12)
                        }
                        ForEach(rows) { row($0) }
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .presentationDetents([.medium, .large])
            .presentationBackground(Theme.background)
        }

        private func row(_ row: PaletteRow) -> some View {
            Button {
                pick(row.id)
            } label: {
                HStack(spacing: 12) {
                    if let dot = row.dot {
                        ListDot(dot, size: 24)
                    } else {
                        Icon(.plus, size: 20).foregroundStyle(Theme.mutedForeground).frame(width: 24)
                    }
                    Text(row.title)
                        .textStyle(.body)
                        .foregroundStyle(Theme.foreground)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if row.isChecked { Icon(.check, size: 20).foregroundStyle(Theme.primary) }
                }
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(row.isChecked ? .isSelected : [])
        }

        private var subject: String? { model.subject(of: itemIds) }

        private func pick(_ id: String) {
            model.pickList(id, for: itemIds, query: query)
            query = ""
        }
    }

    /// iPhone: the lists by themselves, to drag into another order.
    struct ReorderListsSheet: View {
        let model: AppModel

        var body: some View {
            VStack(spacing: 8) {
                SheetHeader(title: "Reorder lists").padding(.horizontal, 24)
                List {
                    ForEach(model.library?.lists ?? []) { list in
                        HStack(spacing: 12) {
                            ItemIcon(item: list, size: 24)
                            Text(list.displayTitle).textStyle(.body).foregroundStyle(Theme.foreground).lineLimit(1)
                        }
                        .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                    .onMove { source, target in
                        guard let from = source.first, let list = model.library?.lists[from] else { return }
                        // The target counts the list itself while it is above.
                        model.library?.moveList(list.id, to: target > from ? target - 1 : target)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .environment(\.editMode, .constant(.active))
            }
            .padding(.top, 24)
            .presentationDetents([.medium, .large])
            .presentationBackground(Theme.background)
        }
    }
#endif
