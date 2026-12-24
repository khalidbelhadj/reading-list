#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// What letting go over a list would do.
    enum ListDrop: Equatable {
        /// The dragged item goes in.
        case add
        /// The dragged list takes the place above, or below.
        case before, after
    }

    extension AppModel {
        /// Follows a row's drag (`dragsToWindow`), so a list under it knows what it would be given.
        func rowDragged(_ page: WindowPage.Content, _ phase: DragSession.Phase) {
            switch phase {
            case .initial, .active: if case .item(let id) = page { lists.draggedId = id }
            default: lists.draggedId = nil
            }
        }

        /// What dropping the row being dragged at `fraction` of the header's height does.
        func dropPreview(onList listId: String, fraction: CGFloat) -> ListDrop? {
            guard let id = lists.draggedId, id != listId, let dragged = item(id) else { return nil }
            if dragged.isList { return fraction < 0.5 ? .before : .after }
            return library?.listMembers[listId]?.contains(id) == true ? nil : .add
        }
    }

    private struct ListDropDelegate: DropDelegate {
        let model: AppModel
        let listId: String
        let height: CGFloat
        @Binding var drop: ListDrop?

        private func preview(_ info: DropInfo) -> ListDrop? {
            model.dropPreview(onList: listId, fraction: info.location.y / max(height, 1))
        }

        func validateDrop(info: DropInfo) -> Bool { model.lists.draggedId != nil }
        func dropEntered(info: DropInfo) { drop = preview(info) }
        func dropExited(info: DropInfo) { drop = nil }

        func dropUpdated(info: DropInfo) -> DropProposal? {
            let next = preview(info)
            if next != drop { drop = next }
            guard let next else { return DropProposal(operation: .forbidden) }
            return DropProposal(operation: next == .add ? .copy : .move)
        }

        func performDrop(info: DropInfo) -> Bool {
            let action = preview(info)
            drop = nil
            guard let action, let id = model.lists.draggedId else { return false }
            withAnimation(Theme.layoutMotion) { _ = model.drop(id, onList: listId, after: action == .after) }
            return true
        }
    }

    private struct ListDropModifier: ViewModifier {
        let model: AppModel
        let listId: String
        @Binding var drop: ListDrop?
        @State private var height: CGFloat = 0

        func body(content: Content) -> some View {
            content
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    height = $0
                }
                // The line a moved list would land on.
                .overlay(alignment: drop == .after ? .bottom : .top) {
                    if drop == .before || drop == .after {
                        Capsule().fill(Theme.primary).frame(height: 2).padding(.horizontal, 8)
                    }
                }
                .onDrop(
                    of: [DraggedPage.contentType],
                    delegate: ListDropDelegate(model: model, listId: listId, height: height, drop: $drop))
        }
    }

    extension View {
        func listDrop(model: AppModel, listId: String, drop: Binding<ListDrop?>) -> some View {
            modifier(ListDropModifier(model: model, listId: listId, drop: drop))
        }
    }
#endif
