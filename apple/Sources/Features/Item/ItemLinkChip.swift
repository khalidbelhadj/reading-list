import DesignKit
import ReadingCore
import SwiftUI

/// The link under an item's title: the link's pill, or the field that adds
/// or edits it. It reads the model in its own body, not the item view's: on
/// the Mac the header is hosted inside the notes editor and only re-rendered
/// from there, so state read here animates and state handed down does not.
struct ItemLinkChip: View {
    let model: AppModel
    let item: Item
    var isEmbedded = false
    /// The header column's width, which the open preview grows to.
    let width: CGFloat

    private var editing: Binding<Bool> {
        Binding(
            get: { model.editingLinkId == item.id },
            set: { model.editingLinkId = $0 ? item.id : nil })
    }

    var body: some View {
        Group {
            if editing.wrappedValue || (item.domain == nil && !isEmbedded) {
                LinkField(editing: editing, link: item.url) { model.setLink(item.id, to: $0) }
            } else if let domain = item.domain {
                LinkPreview(
                    url: item.url, domain: domain, storedFaviconURL: item.faviconUrl,
                    phase: model.pageSnapshots.phase(for: item.url),
                    expanded: Binding(get: { model.isLinkPreviewOpen }, set: { model.isLinkPreviewOpen = $0 }),
                    width: width,
                    onOpen: { model.openLink(item) }, onCopy: { model.copyLink(item) },
                    onIntent: { model.pageSnapshots.load(item.url) })
            }
        }
        // The pill opening into the field and the field settling back into the pill.
        .animation(LinkPreview.motion, value: editing.wrappedValue)
        .animation(LinkPreview.motion, value: item.url)
    }
}
