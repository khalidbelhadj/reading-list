import DesignKit
import Foundation
import NoteEditor
import OSLog
import Observation
import ReadingCore
import SwiftUI

/// One window of the app (the whole app on iPhone): where the person is (an
/// item, the deck, a review) with a back and forward history, over the
/// `AppCore` every window shares.
@MainActor
@Observable
public final class AppModel {
    public enum Phase: Equatable { case starting, needsConfig, signedOut, firstSync, ready }

    /// What the main area shows. The review itself lives in `review`.
    public enum Destination: Hashable, Sendable { case none, item(String), items, deck, review }

    let core: AppCore
    /// The page this window was opened on; nil for the app's main window.
    let startPage: WindowPage.Content?
    public var route: DebugRoute { core.route }
    public var config: AppConfig? { core.config }
    public var session: Session? { core.session }
    public var library: Library? { core.library }
    public var shortcuts: ShortcutStore { core.shortcuts }
    var pageSnapshots: PageSnapshots { core.pageSnapshots }
    #if os(macOS)
        var browserTabs: BrowserTabs { core.browserTabs }
        public var transparency: Transparency { core.transparency }
    #endif
    var isLinkPreviewOpen: Bool {
        get { core.isLinkPreviewOpen }
        set { core.isLinkPreviewOpen = newValue }
    }
    public var settingsTab: SettingsTab {
        get { core.settingsTab }
        set { core.settingsTab = newValue }
    }
    public internal(set) var destination: Destination = .none {
        didSet {
            guard oldValue != destination else { return }
            discardUntouchedNote(leaving: oldValue)
            deleteRequest = nil
            if appliedRoute, startPage == nil { LastDestination.save(destination) }
        }
    }
    var backStack: [Destination] = []
    var forwardStack: [Destination] = []

    public var review: ReviewModel?
    public var isCapturing = false
    /// Where the caret goes when the item just created opens (consumed by its view).
    public var pendingFocus: PendingFocus?
    /// The item made by "New note", until something is written in it or it is left.
    @ObservationIgnored var freshNoteId: String?
    public var isShowingSettings = false
    /// Mac: the command palette while it is open.
    public var palette: PaletteRequest?
    /// The item whose link is being added or edited in place, under its title.
    var editingLinkId: String?
    /// Mac: the sidebar column is showing.
    public var isSidebarVisible: Bool
    /// Asks the open item's editor to scroll to a search match.
    public var reveal: EditorReveal?
    /// iPhone: the side panel is open.
    public var isPanelOpen = false
    public var searchQuery = ""
    /// iPhone: search has the whole screen (the field sits on the keyboard).
    public var isSearchActive = false
    /// Bumped to ask the search field to take focus.
    public private(set) var searchFocusToken = 0
    /// Mac: bumped to move the keyboard into the sidebar's list, or into the open page's list.
    public private(set) var sidebarFocusToken = 0
    public private(set) var pageFocusToken = 0
    /// An item waiting for the delete confirmation.
    public var deleteRequest: String?

    @ObservationIgnored private var appliedRoute = false
    /// The library this window last showed. The main window's model outlives its window, so it can
    /// miss the account changing.
    @ObservationIgnored private weak var enteredLibrary: Library?
    static let logger = Logger(subsystem: "com.khalidbelhadj.readinglist", category: "app")

    public init(core: AppCore, startPage: WindowPage.Content? = nil) {
        self.core = core
        self.startPage = startPage
        // A window opened for one page is about that page.
        isSidebarVisible = startPage == nil
    }

    // MARK: Phase

    public var phase: Phase {
        guard let session else { return .needsConfig }
        switch session.state {
        case .unknown: return .starting
        case .signedOut: return .signedOut
        case .signedIn:
            guard let library else { return .starting }
            return library.hasCompletedFirstSync ? .ready : .firstSync
        }
    }

    public var signInError: String? { session?.signInError }
    public var accountEmail: String? {
        if case .signedIn(let account) = session?.state { return account.email }
        return nil
    }

    /// The account changed or signed out: nothing this window showed is left.
    func leaveLibrary() {
        review = nil
        appliedRoute = false
        destination = .none
        backStack = []
        forwardStack = []
    }

    // MARK: Opening urls and signing in

    /// A widget or shortcut deep link, the sign-in callback, an item link, or a web link with `?item=`.
    public func open(_ url: URL) {
        if let link = DeepLink(url: url) {
            switch link {
            case .review: startReview(scope: .due)
            // The Mac makes the item at once; the iPhone's widget opens its capture sheet.
            case .capture: if Theme.isPhone { isCapturing = true } else { createNote() }
            case .item(let id): openItem(id)
            }
        } else if url.host?.lowercased() == "auth" {
            guard let session else { return }
            Task { await session.handleCallback(url) }
        } else if let id = ItemLink.itemID(from: url) {
            openItem(id)
        }
    }

    /// Email and password (the local stack's dev user). Returns the error to show.
    public func signIn(email: String, password: String) async -> String? {
        guard let session else { return "The app is not configured." }
        do {
            try await session.signIn(email: email, password: password)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    public func signOut(everywhere: Bool = false) {
        guard let session else { return }
        isShowingSettings = false
        Task { await session.signOut(everywhere: everywhere) }
    }

    // MARK: Search

    public func focusSearch() {
        isPanelOpen = true
        isSidebarVisible = true
        searchFocusToken += 1
    }

    /// iPhone: leaves full-screen search for the panel's lists.
    public func endSearch() {
        searchQuery = ""
        isSearchActive = false
    }

    /// Mac: the keyboard goes to the sidebar's list (Escape from a page or the
    /// notes). A hidden sidebar stays hidden: Escape is pressed out of habit.
    public func focusSidebar() {
        guard isSidebarVisible else { return }
        sidebarFocusToken += 1
    }

    /// The review page has a title bar of its own.
    public var isReviewing: Bool { destination == .review && review?.isFinished == false }

    /// Mac: Escape in the notes. Back to the review they were opened from, else to the sidebar.
    func leaveNotes() {
        if isInReviewNotes { review?.closeNotes() } else { focusSidebar() }
    }

    /// Mac: the keyboard goes to the open page's list (Return on All items or Flashcards).
    public func focusPage() { pageFocusToken += 1 }

    // MARK: Navigation

    public var canGoBack: Bool { !backStack.isEmpty || isInReviewNotes }
    public var canGoForward: Bool { !forwardStack.isEmpty }

    /// The review has opened the notes its card comes from.
    var isInReviewNotes: Bool { destination == .review && review?.notes != nil }

    /// The item on screen, on its own page or opened from a review.
    public var currentItem: Item? {
        let id: String
        switch destination {
        case .item(let open): id = open
        case .review:
            guard let notes = review?.notes else { return nil }
            id = notes.itemId
        default: return nil
        }
        return library?.items.first { $0.id == id }
    }

    public func cardCount(for itemId: String) -> Int { library?.cardCount(for: itemId) ?? 0 }

    func navigate(to next: Destination) {
        reveal = nil
        if next != destination {
            if destination != .none { backStack.append(destination) }
            forwardStack = []
            destination = next
        }
        closePanel()
    }

    /// iPhone: the new page is built behind the panel first, and the slide
    /// starts on the next frame. Swapping the page inside the slide's
    /// transaction crossfaded the two pages, and building the new one (its
    /// editor above all) took the slide's first frame, so the slide jumped
    /// ahead. Tapping the open item, which builds nothing, was always smooth.
    private func closePanel() {
        guard isPanelOpen else { return }
        DispatchQueue.main.async { [weak self] in self?.isPanelOpen = false }
    }

    /// Opens an item; with `query`, its notes scroll to the first match.
    public func openItem(_ id: String, revealing query: String? = nil) {
        guard library?.items.contains(where: { $0.id == id }) == true else {
            Notifier.shared.notify(NotifyOptions(title: "That item is not in your reading list yet"))
            return
        }
        navigate(to: .item(id))
        reveal = query.map { EditorReveal(query: $0) }
    }

    public func showDeck() { navigate(to: .deck) }
    public func showAllItems() { navigate(to: .items) }

    /// The most recent item, or nothing when the list is empty.
    public func openLatest() {
        if case .item(let id) = mostRecentDestination { openItem(id) } else { destination = .none }
    }

    public func goBack() {
        if isInReviewNotes {
            review?.closeNotes()
            return
        }
        guard let previous = backStack.popLast() else { return }
        reveal = nil
        forwardStack.append(destination)
        destination = previous
        settleDestination()
    }

    public func goForward() {
        guard let next = forwardStack.popLast() else { return }
        reveal = nil
        backStack.append(destination)
        destination = next
        settleDestination()
    }

    /// A destination that no longer exists (a deleted item, a review that
    /// was left) falls back to an earlier one or the most recent item.
    func settleDestination() {
        func isValid(_ target: Destination) -> Bool {
            switch target {
            case .none, .items, .deck: true
            case .item(let id): library?.items.contains { $0.id == id } == true
            case .review: review != nil
            }
        }
        backStack.removeAll { !isValid($0) }
        forwardStack.removeAll { !isValid($0) }
        if !isValid(destination) { destination = backStack.popLast() ?? mostRecentDestination }
    }

    /// The open item was deleted on another device.
    func itemVanished(_ itemId: String) {
        if isInReviewNotes { review?.drop(itemId: itemId) } else { settleDestination() }
    }

    /// Where the app was when it last ran, if that still exists.
    private var restoredDestination: Destination {
        switch LastDestination.load() {
        case .items: .items
        case .deck: .deck
        case .item(let id) where library?.items.contains(where: { $0.id == id }) == true: .item(id)
        default: mostRecentDestination
        }
    }

    var mostRecentDestination: Destination {
        library?.items.min { ItemSort.compare($0, $1) }.map { .item($0.id) } ?? .none
    }

    /// The first screen once the library is usable: the route a screenshot
    /// asked for, else the most recent item.
    public func enterReady() {
        guard let library else { return }
        if enteredLibrary !== library { leaveLibrary() }
        enteredLibrary = library
        guard !appliedRoute else { return }
        if let startPage {
            appliedRoute = true
            show(startPage)
            return
        }
        destination = route.name == nil ? restoredDestination : mostRecentDestination
        appliedRoute = true
        #if DEBUG && os(macOS)
            if route.fakeTabs { browserTabs.showFake(library.items.prefix(4).map(\.url)) }
        #endif
        switch route.name {
        case "item":
            if let target = route.argument, target != "first" { openItem(target) }
        case "review": startDebugReview(revealed: route.argument == "revealed")
        case "deck": destination = .deck
        case "items": destination = .items
        case "capture": isCapturing = true
        case "new-menu":
            isPanelOpen = true
        case "new-note": createNote()
        case "edit-link":
            if let target = route.argument {
                editLink(target)
            } else if case .item(let id) = mostRecentDestination {
                editLink(id)
            }
        case "panel":
            isPanelOpen = true
            #if DEBUG
                if route.argument == "autoplay" { Task { await autoplayPanel() } }
            #endif
        case "search":
            searchQuery = route.argument ?? ""
            isPanelOpen = true
        case "settings":
            settingsTab = SettingsTab(rawValue: route.argument ?? "") ?? .general
            isShowingSettings = true
        case "reveal":
            // What picking the first result of a notes search does.
            if let query = route.argument, let itemId = library.search(query).first?.itemId {
                openItem(itemId, revealing: query)
            }
        case "palette": palette = PaletteRequest(route: route.argument)
        #if DEBUG && os(macOS)
            case "window": openDebugWindow()
        #endif
        #if DEBUG
            case "flow": runDebugFlow()
            case "delete":
                Task {
                    // The item's page comes first, as it does for a person.
                    try? await Task.sleep(for: .milliseconds(600))
                    deleteRequest = currentItem?.id
                }
        #endif
        default: break
        }
    }
}

#if DEBUG
    extension AppModel {
        /// `-screen panel:autoplay`: opens and closes the panel slowly, for recording its motion.
        func autoplayPanel() async {
            while !Task.isCancelled {
                isPanelOpen = false
                try? await Task.sleep(for: .seconds(2))
                isPanelOpen = true
                try? await Task.sleep(for: .seconds(4))
            }
        }
    }
#endif
