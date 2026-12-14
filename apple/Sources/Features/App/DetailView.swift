import DesignKit
import SwiftUI

/// The main area: the open item, the deck, the review, or a quiet prompt
/// when nothing is selected.
public struct DetailView: View {
    let model: AppModel
    @State private var isScrolled = false

    public init(model: AppModel) { self.model = model }

    public var body: some View {
        Group {
            switch model.destination {
            case .item(let id): ItemView(model: model, itemId: id).id(id)
            case .items: ItemsPage(model: model)
            case .deck:
                #if os(iOS)
                    PhoneDeckView(model: model)
                #else
                    DeckView(model: model, isScrolled: $isScrolled)
                #endif
            case .review: ReviewScreen(model: model)
            case .none: noSelection
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        #if os(macOS)
            // The toolbar has no fill; a hairline appears under it once the page scrolls beneath.
            .overlay(alignment: .top) {
                Rectangle().fill(Theme.hairline).frame(height: 1)
                .opacity(isScrolled && model.destination == .deck ? 1 : 0)
                .animation(Theme.stateMotion, value: isScrolled)
                .ignoresSafeArea(edges: .top)
                .offset(y: Self.toolbarHeight)
                .allowsHitTesting(false)
            }
        #endif
    }

    #if os(macOS)
        private static let toolbarHeight: CGFloat = 52
    #endif

    /// No selection is not an error: a quiet prompt, or the empty-library line.
    @ViewBuilder
    private var noSelection: some View {
        if model.library?.items.isEmpty == false {
            Text("Select an item, or press ⌘K")
                .textStyle(.body)
                .foregroundStyle(Theme.mutedForeground)
        } else {
            EmptyState(title: "No items yet", description: "Press New to save a link.")
        }
    }
}
