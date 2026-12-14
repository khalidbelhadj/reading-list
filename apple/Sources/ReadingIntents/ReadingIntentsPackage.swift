import AppIntents

/// The app and the widget extension each name this in their own
/// `AppIntentsPackage`, so the system finds these intents, entities and
/// shortcuts although they live in a Swift package.
public struct ReadingIntentsPackage: AppIntentsPackage {}
