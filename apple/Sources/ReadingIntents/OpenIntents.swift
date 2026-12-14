import AppIntents
import Foundation
import ReadingCore

/// Opens the app on one of its deep links. The shell does the routing; see
/// `DeepLink`.
private func open(_ link: DeepLink) -> some IntentResult & OpensIntent {
    .result(opensIntent: OpenURLIntent(link.url(scheme: AppConfig.urlScheme())))
}

public struct OpenItemIntent: AppIntent {
    public static let title: LocalizedStringResource = "Open item"
    public static let description = IntentDescription("Opens an item from your reading list.", categoryName: "Reading")

    @Parameter(title: "Item")
    public var item: ItemEntity

    public static var parameterSummary: some ParameterSummary { Summary("Open \(\.$item)") }

    public init() {}

    public init(item: ItemEntity) {
        self.item = item
    }

    public func perform() async throws -> some IntentResult & OpensIntent { open(.item(item.id)) }
}

public struct StartReviewIntent: AppIntent {
    public static let title: LocalizedStringResource = "Start review"
    public static let description = IntentDescription("Opens your due flashcards.", categoryName: "Reading")

    public init() {}

    public func perform() async throws -> some IntentResult & OpensIntent { open(.review) }
}

/// The Control Center button and the Lock Screen action: the app opens on
/// its New sheet, offering a link from the clipboard.
public struct CaptureIntent: AppIntent {
    public static let title: LocalizedStringResource = "New item"
    public static let description = IntentDescription("Opens the app ready to save something.", categoryName: "Capture")

    public init() {}

    public func perform() async throws -> some IntentResult & OpensIntent { open(.capture) }
}
