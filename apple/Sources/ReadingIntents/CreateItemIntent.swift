import AppIntents
import Foundation
import ReadingCore

/// Saves a link, or a note, the way the app's New button does: written to the
/// local database at once and sent to the server the next time the app syncs.
public struct CreateItemIntent: AppIntent {
    public static let title: LocalizedStringResource = "Save to Reading List"
    public static let description = IntentDescription(
        "Saves a link, a note or both as a new item.", categoryName: "Capture")

    @Parameter(title: "Link")
    public var link: URL?

    @Parameter(title: "Notes")
    public var notes: String?

    @Parameter(title: "Title")
    public var itemTitle: String?

    public static var parameterSummary: some ParameterSummary {
        Summary("Save \(\.$link) to Reading List") {
            \.$notes
            \.$itemTitle
        }
    }

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ReturnsValue<ItemEntity> & ProvidesDialog {
        var address = link?.absoluteString
        var text = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        // A shared snippet that is just a link is a link.
        if address == nil, let candidate = text, Self.looksLikeLink(candidate) {
            address = candidate
            text = nil
        }
        if address == nil, text?.isEmpty != false {
            address = try await $link.requestValue("What link should I save?").absoluteString
        }
        guard address != nil || text?.isEmpty == false else { throw IntentFailure.nothingToSave }
        guard let library = Library.openLocal() else { throw IntentFailure.signedOut }
        defer { library.stop() }
        let id = library.createItem(
            url: address ?? "", title: itemTitle ?? "", notes: text?.isEmpty == false ? text : nil)
        WidgetReload.requestNow()
        guard let item = library.items.first(where: { $0.id == id }) else { throw IntentFailure.nothingToSave }
        return .result(value: ItemEntity(item), dialog: "Saved to your reading list.")
    }

    static func looksLikeLink(_ text: String) -> Bool {
        guard !text.contains(where: \.isWhitespace), let url = URL(string: text), let scheme = url.scheme?.lowercased()
        else { return false }
        return (scheme == "http" || scheme == "https") && url.host?.isEmpty == false
    }
}
