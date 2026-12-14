import AppIntents
import ReadingCore
import ReadingIntents
import SwiftUI
import WidgetKit

/// Control Center, Lock Screen and Action button: New item. Opens the app on
/// its capture sheet (the app offers a link from the clipboard).
public struct CaptureControl: ControlWidget {
    public init() {}

    public var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "CaptureControl") {
            ControlWidgetButton(action: CaptureIntent()) {
                Label("New item", systemImage: "plus")
            }
        }
        .displayName("New item")
        .description("Save a link or a note.")
    }
}

/// Opens review; shows how many cards are due.
public struct ReviewControl: ControlWidget {
    public init() {}

    public var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "ReviewControl", provider: DueProvider()) { due in
            ControlWidgetButton(action: StartReviewIntent()) {
                Label(due > 0 ? "\(due) due" : "Review", systemImage: "rectangle.stack")
            }
        }
        .displayName("Review")
        .description("Open your flashcards. Shows how many are due.")
    }
}

struct DueProvider: ControlValueProvider {
    let previewValue = 12

    func currentValue() async throws -> Int {
        LibraryReader.open()?.reviewSummary().dueCount ?? 0
    }
}
