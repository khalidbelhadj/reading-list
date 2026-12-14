import DesignKit
import SwiftUI

/// The main area: the open item, the deck, the review, or a quiet empty state.
public struct DetailView: View {
    let model: AppModel

    public init(model: AppModel) { self.model = model }

    public var body: some View {
        Group {
            switch model.destination {
            case .item(let id): ItemView(model: model, itemId: id).id(id)
            case .deck: DeckView(model: model)
            case .review: ReviewScreen(model: model)
            case .none:
                if model.library?.items.isEmpty == false {
                    EmptyState(title: "Nothing open", description: "Choose an item from the sidebar.")
                } else {
                    EmptyState(title: "No items yet", description: "Press New to save a link.")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }
}
