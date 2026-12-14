import AppIntents

/// What shows up in Shortcuts, Spotlight and Siri without any setup.
public struct ReadingListShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CreateItemIntent(),
            phrases: ["Save a link in \(.applicationName)", "Add to \(.applicationName)"],
            shortTitle: "Save a link", systemImageName: "plus")
        AppShortcut(
            intent: StartReviewIntent(),
            phrases: ["Start reviewing in \(.applicationName)", "Review with \(.applicationName)"],
            shortTitle: "Review", systemImageName: "rectangle.stack")
        AppShortcut(
            intent: DueCountIntent(),
            phrases: ["How many cards are due in \(.applicationName)"],
            shortTitle: "Cards due", systemImageName: "number")
        AppShortcut(
            intent: OpenItemIntent(),
            phrases: ["Open \(\.$item) in \(.applicationName)"],
            shortTitle: "Open item", systemImageName: "doc.text")
        AppShortcut(
            intent: SearchItemsIntent(),
            phrases: ["Search \(.applicationName)"],
            shortTitle: "Search", systemImageName: "magnifyingglass")
        AppShortcut(
            intent: AddCardIntent(),
            phrases: ["Add a flashcard in \(.applicationName)"],
            shortTitle: "Add flashcard", systemImageName: "rectangle.badge.plus")
    }
}
