import AppIntents
import ReadingIntents
import ReadingWidgets
import SwiftUI
import WidgetKit

@main
struct ReadingListWidgets: WidgetBundle {
    var body: some Widget {
        ReviewWidget()
        ReadingListWidget()
        CaptureWidget()
        CaptureControl()
        ReviewControl()
    }
}

/// So the system finds the intents and configuration that live in packages.
struct ReadingListWidgetsIntents: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [ReadingWidgetsPackage.self] }
}
