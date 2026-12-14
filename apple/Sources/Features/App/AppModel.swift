import DesignKit
import Foundation
import OSLog
import Observation
import ReadingCore
import SwiftUI

/// The app's one singleton: the session, and once signed in the library for
/// that account. It decides which screen the root shows, owns where the
/// person is (an item, the deck, a review) with a back and forward history,
/// and turns the library's notices into notifications.
@MainActor
@Observable
public final class AppModel {
    public enum Phase: Equatable { case starting, needsConfig, signedOut, firstSync, ready }

    /// What the main area shows. The review itself lives in `review`.
    public enum Destination: Hashable, Sendable { case none, item(String), deck, review }

    public let route: DebugRoute
    public let config: AppConfig?
    public let session: Session?
    public private(set) var library: Library?
    public internal(set) var destination: Destination = .none
    var backStack: [Destination] = []
    var forwardStack: [Destination] = []

    public var review: ReviewModel?
    public var isCapturing = false
    public var isShowingSettings = false
    /// iPhone: the side panel is open.
    public var isPanelOpen = false
    public var searchQuery = ""
    /// Bumped to ask the search field to take focus.
    public private(set) var searchFocusToken = 0
    /// An item waiting for the delete confirmation.
    public var deleteRequest: String?
    /// iPhone: a link to show in the in-app browser.
    public var browserLink: URL?

    @ObservationIgnored private var openedUserId: String?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    @ObservationIgnored private var attemptedDevSignIn = false
    @ObservationIgnored private var appliedRoute = false
    static let logger = Logger(subsystem: "com.khalidbelhadj.readinglist", category: "app")

    public init(route: DebugRoute = .current) {
        self.route = route
        let config = AppConfig.load()
        self.config = config
        session = config.map { Session(config: $0) }
        guard let session else { return }
        session.start()
        track()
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

    /// Follows the session: opens the library for an account, closes it on
    /// sign out. Observation fires once per change, so it re-arms itself.
    private func track() {
        guard let session else { return }
        withObservationTracking {
            _ = session.state
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.sessionChanged()
                self?.track()
            }
        }
    }

    private func sessionChanged() {
        guard let session, let config else { return }
        switch session.state {
        case .unknown:
            break
        case .signedOut:
            closeLibrary()
            if route.signInDev, config.isLocal, !attemptedDevSignIn {
                attemptedDevSignIn = true
                Task { try? await session.signIn(email: DevUser.email, password: DevUser.password) }
            }
        case .signedIn(let account):
            guard openedUserId != account.userId else { return }
            closeLibrary()
            do {
                let opened = try Library.open(account: account, config: config)
                library = opened
                openedUserId = account.userId
                forwardNotices(from: opened)
            } catch {
                Self.logger.error("could not open library: \(String(describing: error), privacy: .public)")
                Notifier.shared.notify(NotifyOptions(title: "Could not open your reading list", tone: .error))
            }
        }
    }

    private func closeLibrary() {
        noticeTask?.cancel()
        library?.stop()
        library = nil
        openedUserId = nil
        review = nil
        destination = .none
        backStack = []
        forwardStack = []
        appliedRoute = false
    }

    private func forwardNotices(from library: Library) {
        noticeTask = Task { @MainActor in
            for await notice in library.notices {
                Notifier.shared.notify(NotifyOptions(title: notice.message, tone: notice.isError ? .error : .standard))
            }
        }
    }

    // MARK: Opening urls and signing in

    /// A widget or shortcut deep link, the sign-in callback, an item link, or a web link with `?item=`.
    public func open(_ url: URL) {
        if let link = DeepLink(url: url) {
            switch link {
            case .review: startReview(scope: .due)
            case .capture: isCapturing = true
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

    public func signOut() {
        guard let session else { return }
        isShowingSettings = false
        Task { await session.signOut(everywhere: false) }
    }

    // MARK: Search

    public func focusSearch() {
        isPanelOpen = true
        searchFocusToken += 1
    }

    // MARK: Navigation

    public var canGoBack: Bool { !backStack.isEmpty }
    public var canGoForward: Bool { !forwardStack.isEmpty }

    public var currentItem: Item? {
        guard case .item(let id) = destination else { return nil }
        return library?.items.first { $0.id == id }
    }

    public func cardCount(for itemId: String) -> Int { library?.cardCount(for: itemId) ?? 0 }

    func navigate(to next: Destination) {
        isPanelOpen = false
        guard next != destination else { return }
        if destination != .none { backStack.append(destination) }
        forwardStack = []
        destination = next
    }

    public func openItem(_ id: String) {
        guard library?.items.contains(where: { $0.id == id }) == true else {
            Notifier.shared.notify(NotifyOptions(title: "That item is not in your reading list yet"))
            return
        }
        navigate(to: .item(id))
    }

    public func showDeck() { navigate(to: .deck) }

    public func goBack() {
        guard let previous = backStack.popLast() else { return }
        forwardStack.append(destination)
        destination = previous
        settleDestination()
    }

    public func goForward() {
        guard let next = forwardStack.popLast() else { return }
        backStack.append(destination)
        destination = next
        settleDestination()
    }

    /// A destination that no longer exists (a deleted item, a review that
    /// was left) falls back to an earlier one or the most recent item.
    func settleDestination() {
        func isValid(_ target: Destination) -> Bool {
            switch target {
            case .none, .deck: true
            case .item(let id): library?.items.contains { $0.id == id } == true
            case .review: review != nil
            }
        }
        backStack.removeAll { !isValid($0) }
        forwardStack.removeAll { !isValid($0) }
        if !isValid(destination) { destination = backStack.popLast() ?? mostRecentDestination }
    }

    var mostRecentDestination: Destination {
        library?.items.min { ItemSort.compare($0, $1) }.map { .item($0.id) } ?? .none
    }

    /// The first screen once the library is usable: the route a screenshot
    /// asked for, else the most recent item.
    public func enterReady() {
        guard !appliedRoute, library != nil else { return }
        appliedRoute = true
        destination = mostRecentDestination
        switch route.name {
        case "item":
            if let target = route.argument, target != "first" { openItem(target) }
        case "review": startDebugReview(revealed: route.argument == "revealed")
        case "deck": destination = .deck
        case "capture": isCapturing = true
        case "panel": isPanelOpen = true
        case "search":
            searchQuery = route.argument ?? ""
            isPanelOpen = true
        case "settings": isShowingSettings = true
        #if DEBUG
            case "flow": runDebugFlow()
        #endif
        default: break
        }
    }
}

enum DevUser {
    static let email = "dev@reading.local"
    static let password = "devpassword123"
}
