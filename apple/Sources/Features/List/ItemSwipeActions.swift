#if os(iOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    extension View {
        /// The item swipes on a list row: star and lists from the leading edge, delete and
        /// read from the trailing one. A list, as a row or as its group's header, has star and
        /// delete. Shared by the panel and the All items page.
        @ViewBuilder
        func itemSwipeActions(model: AppModel, item: Item) -> some View {
            if item.isList {
                swipeActions(edge: .leading, allowsFullSwipe: true) { starSwipe(model: model, item: item) }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        // Not the destructive role, which takes the row away before the question is answered.
                        Button {
                            model.deleteRequest = item.id
                        } label: {
                            SwipeLabel(.delete)
                        }
                        .tint(SwipeKind.delete.tint)
                    }
            } else {
                swipesForItem(model: model, item: item)
            }
        }

        private func starSwipe(model: AppModel, item: Item) -> some View {
            Button {
                model.toggleStar(item.id)
            } label: {
                SwipeLabel(.star(isStarred: item.starred))
            }
            .tint(SwipeKind.star(isStarred: item.starred).tint)
        }

        private func swipesForItem(model: AppModel, item: Item) -> some View {
            swipeActions(edge: .leading, allowsFullSwipe: true) {
                starSwipe(model: model, item: item)
                Button {
                    model.chooseLists(for: [item.id])
                } label: {
                    SwipeLabel(.lists)
                }
                .tint(SwipeKind.lists.tint)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) {
                    model.delete(item.id)
                } label: {
                    SwipeLabel(.delete)
                }
                .tint(SwipeKind.delete.tint)
                Button {
                    model.toggleRead(item.id)
                } label: {
                    SwipeLabel(.read(isRead: item.read))
                }
                .tint(SwipeKind.read(isRead: item.read).tint)
            }
        }
    }
#endif
