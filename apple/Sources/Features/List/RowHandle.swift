import DesignKit
import ReadingCore
import SwiftUI

#if os(macOS)
    /// On a row that can be chosen with others and dragged: starts the drag, leaves a gap while the row is
    /// lifted, and joins its highlight to its neighbours'.
    private struct RowHandle: ViewModifier {
        let model: AppModel
        let item: Item
        let rowId: String
        let place: ListPlace
        let isPreview: Bool
        @State private var size = CGSize.zero
        @State private var hasBegun = false
        @GestureState private var isHeld = false
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        func body(content: Content) -> some View {
            content
                .environment(\.selectionJoin, model.selection.join(rowId, in: place))
                // Several highlights: none of them slides.
                .transformEnvironment(\.selectionNamespace) {
                    if model.selection.isActive(in: place) { $0 = nil }
                }
                .onGeometryChange(for: CGSize.self) {
                    $0.size
                } action: {
                    size = $0
                }
                .opacity(model.rowDrag.hides(rowId, in: place) ? 0 : 1)
                // Before the row's own buttons, which still get a click that does not move.
                .highPriorityGesture(
                    DragGesture(minimumDistance: 4)
                        .updating($isHeld) { _, isHeld, _ in isHeld = true }
                        .onChanged { value in
                            guard !hasBegun else { return }
                            hasBegun = true
                            model.dragRow(
                                rowId, of: item, in: place, isPreview: isPreview, at: value.location, size: size,
                                swings: !reduceMotion)
                        }
                )
                .onChange(of: isHeld) { _, isHeld in if !isHeld { hasBegun = false } }
        }
    }

    extension AppModel {
        /// Picks up a row: with all the chosen ones when it is one of them, else by itself.
        func dragRow(
            _ rowId: String, of item: Item, in place: ListPlace, isPreview: Bool, at location: CGPoint, size: CGSize,
            swings: Bool
        ) {
            let isChosen = selection.contains(rowId, in: place)
            let ids = isChosen ? selection.itemIds : [item.id]
            rowDrag.begin(
                RowDrag.Load(
                    rowIds: isChosen ? Set(selection.rows.map(\.id)) : [rowId], place: place, itemIds: ids,
                    pressed: item.id, isPreview: isPreview),
                at: location, rowSize: size, swings: swings,
                accepts: { [weak self] destination, _ in self?.offer(ids, on: destination) },
                onDrop: { [weak self] target in self?.drop(ids, on: target) ?? false })
        }

        /// What dropping them there does; nil when nothing would change.
        func offer(_ ids: [String], on destination: RowDestination) -> RowDrag.Target.Offer? {
            let dropped = ids.compactMap { item($0) }
            if let list = dropped.first(where: \.isList) {
                guard dropped.count == 1, case .list(let id) = destination, id != list.id else { return nil }
                return .beside
            }
            let changes =
                switch destination {
                case .starred: dropped.contains { !$0.starred }
                case .list(let id): dropped.contains { library?.listMembers[id]?.contains($0.id) != true }
                }
            return changes ? .into : nil
        }

        /// False when they go back where they were.
        func drop(_ ids: [String], on target: RowDrag.Target?) -> Bool {
            guard let target else {
                // Outside the app's windows, one opens in a window of its own.
                return ids.count == 1 && core.windows.drop(.item(ids[0]))
            }
            withAnimation(Theme.layoutMotion) {
                switch (target.destination, target.edge) {
                case (.starred, _): set(.starred, of: ids, to: true)
                case (.list(let id), nil): setItems(ids, inList: id, true)
                case (.list(let id), let edge?): place(ids[0], beside: id, below: edge == .bottom)
                }
            }
            return true
        }
    }
#endif

extension View {
    /// Mac: the row can be chosen with others, and dragged onto Starred or a list, or out of the window.
    @ViewBuilder
    func rowHandle(
        _ item: Item, id: String, in place: ListPlace, isPreview: Bool = false, model: AppModel
    ) -> some View {
        #if os(macOS)
            modifier(RowHandle(model: model, item: item, rowId: id, place: place, isPreview: isPreview))
        #else
            self
        #endif
    }
}
