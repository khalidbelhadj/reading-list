import AppIntents
import ReadingIntents

/// So the system finds the App Intents, entities and shortcuts that live in
/// the ReadingIntents package.
struct ReadingListIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [ReadingIntentsPackage.self] }
}
