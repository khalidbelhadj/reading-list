import DesignKit
import SwiftUI

/// The open item's menu: a round glass button on iPhone, a toolbar button on
/// the Mac. Empty when no item is open.
public struct ItemMenu: View {
    let model: AppModel

    public init(model: AppModel) { self.model = model }

    public var body: some View {
        if let item = model.currentItem {
            Menu {
                ItemMenuContent(model: model, item: item) { model.deleteRequest = item.id }
            } label: {
                #if os(iOS)
                    RoundGlassLabel(.dots)
                #else
                    Icon(.dots)
                #endif
            }
            #if os(iOS)
                .buttonStyle(.plain)
            #else
                .menuStyle(.button)
                // The ghost icon button: it answers the pointer before the click.
                .buttonStyle(.kit(.ghost, .iconMd))
                .menuIndicator(.hidden)
                .confirmsDelete(
                    of: item, model: model,
                    isPresented: Binding(
                        get: { model.deleteRequest == item.id }, set: { if !$0 { model.deleteRequest = nil } }))
            #endif
            .accessibilityLabel("Item menu")
        }
    }
}
