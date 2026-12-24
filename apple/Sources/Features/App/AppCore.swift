import DesignKit
import Foundation
import OSLog
import Observation
import ReadingCore

/// What every window shares: the session, and once signed in the library for
/// that account, the shortcuts and the caches. Each window has its own
/// `AppModel` over it, for where that window is.
@MainActor
@Observable
public final class AppCore {
    let route: DebugRoute
    let config: AppConfig?
    let session: Session?
    var library: Library?
    private(set) var openedUserId: String?
    /// Which groups are folded, and the row being dragged onto a list.
    let lists = ListsState()
    /// The keys each command answers to, with this Mac's own changes.
    let shortcuts = ShortcutStore()
    /// Pictures of item pages for the link preview.
    let pageSnapshots = PageSnapshots()
    #if os(macOS)
        /// The browsers' open tabs, for the sidebar's Open tabs and Open link.
        let browserTabs = BrowserTabs()
        /// How see-through the glass is: one setting for every window.
        let transparency = Transparency()
        /// Finds, downloads and installs new versions.
        let updater = Updater()
        /// The open windows, and the one the menu bar acts on.
        public let windows = AppWindows()
    #endif
    /// The link preview under an item's title is open: one choice for every item, kept across launches.
    var isLinkPreviewOpen = UserDefaults.standard.bool(forKey: "linkPreviewOpen") {
        didSet { UserDefaults.standard.set(isLinkPreviewOpen, forKey: "linkPreviewOpen") }
    }
    /// The Settings tab to show when settings open (Mac Settings window).
    var settingsTab: SettingsTab = .general

    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    @ObservationIgnored private var attemptedDevSignIn = false

    public init(route: DebugRoute = .current) {
        self.route = route
        #if os(macOS)
            updater.start()
            #if DEBUG
                if let stage = route.fakeUpdate { updater.showFake(stage) }
            #endif
        #endif
        let config = AppConfig.load()
        self.config = config
        session = config.map { Session(config: $0) }
        guard let session else { return }
        session.start()
        track()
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
                AppModel.logger.error("could not open library: \(String(describing: error), privacy: .public)")
                Notifier.shared.notify(NotifyOptions(title: "Could not open your reading list", tone: .error))
            }
        }
    }

    private func closeLibrary() {
        noticeTask?.cancel()
        library?.stop()
        library = nil
        openedUserId = nil
    }

    private func forwardNotices(from library: Library) {
        noticeTask = Task { @MainActor in
            for await notice in library.notices {
                Notifier.shared.notify(NotifyOptions(title: notice.message, tone: notice.isError ? .error : .standard))
            }
        }
    }
}

enum DevUser {
    static let email = "dev@reading.local"
    static let password = "devpassword123"
}
