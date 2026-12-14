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
                ItemMenuContent(model: model, item: item)
            } label: {
                #if os(iOS)
                    RoundGlassLabel(.dots)
                #else
                    Image(systemName: "ellipsis").foregroundStyle(Theme.mutedForeground)
                #endif
            }
            #if os(iOS)
                .buttonStyle(.plain)
            #else
                .menuIndicator(.hidden)
            #endif
            .accessibilityLabel("Item menu")
        }
    }
}
