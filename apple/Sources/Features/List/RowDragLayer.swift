#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// Over the whole window: the rows being dragged, on a pane of glass that swings as it is moved.
    public struct RowDragLayer: View {
        private let model: AppModel

        public init(model: AppModel) { self.model = model }

        public var body: some View {
            ZStack(alignment: .topLeading) {
                Color.clear
                if model.rowDrag.load != nil { LiftedRows(model: model, drag: model.rowDrag) }
            }
            .background { RowDragLayerProbe(views: model.rowDrag.views) }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private struct LiftedRows: View {
        let model: AppModel
        let drag: RowDrag
        @State private var height: CGFloat = 1
        @Environment(\.colorScheme) private var scheme
        private static let inset: CGFloat = 4

        var body: some View {
            let ids = drag.shownItemIds
            let more = (drag.load?.itemIds.count ?? 0) - ids.count
            VStack(alignment: .leading, spacing: 0) {
                ForEach(ids.compactMap { model.item($0) }) { row($0) }
                if more > 0 {
                    Text("\(more) more")
                        .textStyle(.small)
                        .foregroundStyle(Theme.mutedForeground)
                        .padding(.horizontal, 8)
                        .frame(height: Theme.listRowHeight)
                }
            }
            .frame(width: max(drag.width, 1))
            .padding(Self.inset)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: {
                height = max($0, 1)
            }
            // Denser than a list's: it is held over other rows, whose icons would show through as smears.
            // In dark mode that much tint turns the glass black.
            .liftedPane(tilt: drag.tilt, grip: grip, isLifted: drag.isLifted, tint: scheme == .dark ? 0.4 : 0.8)
            .scaleEffect(drag.isTaken ? 0.4 : 1, anchor: grip)
            .opacity(drag.isTaken ? 0 : 1)
            // Apart from the pointer's place, which is never animated while it is held.
            .offset(x: -drag.hold.width - Self.inset, y: -drag.hold.height - Self.inset)
            // Held near its right end, it stays in the window, and off the line of the sidebar's own rows.
            .offset(x: max(drag.pointer.x, drag.hold.width + (drag.isLifted ? 20 : 0)), y: drag.pointer.y)
            .onAppear { drag.lift() }
        }

        /// Where the pointer is on the pane: it swings, and shrinks, about that point.
        private var grip: UnitPoint {
            UnitPoint(
                x: (drag.hold.width + Self.inset) / max(drag.width + Self.inset * 2, 1),
                y: (drag.hold.height + Self.inset) / height)
        }

        @ViewBuilder
        private func row(_ item: Item) -> some View {
            if drag.load?.isPreview == true, !drag.isOverSidebar {
                ItemRow(
                    title: item.displayTitle, domain: item.domain ?? "", url: item.url,
                    storedFaviconURL: item.faviconUrl, starred: item.starred, read: item.read,
                    cardCount: model.cardCount(shownFor: item), density: .preview, dot: item.dot)
            } else {
                ItemListRow(item: item, cardCount: model.cardCount(shownFor: item))
            }
        }
    }
#endif
