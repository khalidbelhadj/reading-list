import SwiftUI

#if os(macOS)
    import DesignKit

    /// What a dragged row carries. Only this app sees it: Finder would take
    /// a link or text dropped on the desktop and make a file of it.
    private struct DraggedPage: Codable, Transferable {
        let page: WindowPage.Content

        static var transferRepresentation: some TransferRepresentation {
            CodableRepresentation(contentType: .json).visibility(.ownProcess)
        }
    }

    private struct DragToWindow: ViewModifier {
        let model: AppModel
        let page: WindowPage.Content
        let title: String

        func body(content: Content) -> some View {
            content
                .draggable(DraggedPage(page: page)) {
                    Text(title)
                        .textStyle(.body, .medium)
                        .foregroundStyle(Theme.foreground)
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .frame(maxWidth: 260, minHeight: 28, alignment: .leading)
                        .background(Theme.surface, in: Theme.controlShape)
                }
                .onDragSessionUpdated { session in
                    guard case .ended(let operation) = session.phase else { return }
                    switch operation {
                    case .cancel, .forbidden: model.core.windows.drop(page)
                    default: break
                    }
                }
        }
    }
#endif

extension View {
    /// Mac: dragged out of the window, the row opens as a window of its own where it is let go.
    @ViewBuilder
    func dragsToWindow(_ page: WindowPage.Content, title: String, model: AppModel) -> some View {
        #if os(macOS)
            modifier(DragToWindow(model: model, page: page, title: title))
        #else
            self
        #endif
    }
}
