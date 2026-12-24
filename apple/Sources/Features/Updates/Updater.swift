#if os(macOS)
    import AppKit
    import DesignKit
    import OSLog
    import Observation

    /// Keeps the Mac app current: looks for a newer release on launch and when the app comes to the
    /// front (hourly at most), downloads it when asked and swaps it in on a restart. Notifications and
    /// Settings both show `state`. Off in builds without a feed, which is all but the release ones.
    @MainActor
    @Observable
    public final class Updater {
        enum State: Equatable {
            case idle
            case checking
            case upToDate
            case available(AppUpdate)
            case downloading(AppUpdate, Double)
            case ready(AppUpdate, app: URL)
        }

        private(set) var state = State.idle
        /// Why the last check or download came to nothing, until the next try.
        private(set) var problem: String?
        let version: String
        private(set) var isEnabled: Bool

        private let build: Int
        private let feed: URL?
        /// When GitHub last answered.
        private(set) var lastCheck: Date?
        /// The build already announced, so closing its notification is the end of it until a relaunch.
        @ObservationIgnored private var announcedBuild: Int?
        @ObservationIgnored private var notification: UUID?
        private static let checkInterval: TimeInterval = 3600
        private static let logger = Logger(subsystem: "com.khalidbelhadj.readinglist", category: "updates")

        init(info: [String: Any] = Bundle.main.infoDictionary ?? [:]) {
            version = info["CFBundleShortVersionString"] as? String ?? ""
            build = (info["CFBundleVersion"] as? String).flatMap { Int($0) } ?? 0
            feed = (info["RLUpdateFeed"] as? String).flatMap { $0.isEmpty ? nil : URL(string: $0) }
            isEnabled = feed != nil
        }

        /// Begins the automatic checks.
        func start() {
            guard feed != nil else { return }
            NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.checkIfDue() }
            }
            checkIfDue()
        }

        private func checkIfDue() {
            if let lastCheck, Date.now.timeIntervalSince(lastCheck) < Self.checkInterval { return }
            Task { await check(quietly: true) }
        }

        /// A quiet check says nothing unless it finds an update, and then with a notification. One asked
        /// for answers in Settings, where it was asked.
        func check(quietly: Bool = false) async {
            guard let feed, !isBusy else { return }
            let previous = state
            if !quietly {
                state = .checking
                problem = nil
            }
            do {
                var request = URLRequest(url: feed, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                let (data, response) = try await URLSession.shared.data(for: request)
                if let status = (response as? HTTPURLResponse)?.statusCode, status != 200 {
                    throw UpdateInstaller.Failure.badResponse(status)
                }
                let update = try AppUpdate(release: data)
                lastCheck = .now
                // A download may have begun, or a check been asked for, while this one was out.
                guard state == (quietly ? previous : .checking) else { return }
                problem = nil
                guard let update, update.build > build else {
                    state = .upToDate
                    return
                }
                state = .available(update)
                if quietly { announce(update) } else { announcedBuild = update.build }
            } catch {
                Self.logger.error("update check failed: \(String(describing: error), privacy: .public)")
                guard !quietly else { return }
                state = previous
                problem = "Could not check for updates"
            }
        }

        private var isBusy: Bool {
            switch state {
            case .checking, .downloading, .ready: true
            case .idle, .upToDate, .available: false
            }
        }

        /// From the notification: a word that it began, as there is nothing else to see there.
        private func downloadFromNotification() {
            download()
            guard case .downloading(let update, _) = state else { return }
            Notifier.shared.notify(
                NotifyOptions(
                    title: "Downloading \(update.version)", description: "Progress is in Settings.",
                    icon: .download, iconColor: Theme.primary))
        }

        func download() {
            guard case .available(let update) = state else { return }
            dismissNotification()
            problem = nil
            state = .downloading(update, 0)
            Task {
                do {
                    let app = try await UpdateInstaller.prepare(update, replacing: Bundle.main.bundleURL) { fraction in
                        Task { @MainActor [weak self] in self?.advance(to: fraction) }
                    }
                    state = .ready(update, app: app)
                    announceReady(update)
                } catch {
                    Self.logger.error("update failed: \(String(describing: error), privacy: .public)")
                    state = .available(update)
                    fail(
                        error as? UpdateInstaller.Failure == .notReplaceable
                            ? "Move Reading List to Applications, then try again"
                            : "Could not download \(update.version)")
                }
            }
        }

        private func advance(to fraction: Double) {
            guard case .downloading(let update, let current) = state, fraction > current else { return }
            state = .downloading(update, fraction)
        }

        func restart() {
            guard case .ready(_, let app) = state else { return }
            do {
                try UpdateInstaller.swapAfterQuit(
                    app, for: Bundle.main.bundleURL, waitingFor: ProcessInfo.processInfo.processIdentifier)
                NSApp.terminate(nil)
            } catch {
                Self.logger.error("could not restart: \(String(describing: error), privacy: .public)")
                fail("Could not restart to update")
            }
        }

        // MARK: Notifications

        private func announce(_ update: AppUpdate) {
            guard announcedBuild != update.build else { return }
            announcedBuild = update.build
            show(
                NotifyOptions(
                    title: "Update available", description: "Reading List \(update.version) is ready to download.",
                    icon: .download, iconColor: Theme.primary,
                    actions: [
                        NotifyAction(label: "Later"),
                        NotifyAction(label: "Download", primary: true) { [weak self] in self?.downloadFromNotification()
                        },
                    ]))
        }

        private func announceReady(_ update: AppUpdate) {
            show(
                NotifyOptions(
                    title: "Update ready", description: "Restart to use Reading List \(update.version).",
                    icon: .circleCheck, iconColor: Theme.primary,
                    actions: [
                        NotifyAction(label: "Later"),
                        NotifyAction(label: "Restart", primary: true) { [weak self] in self?.restart() },
                    ]))
        }

        private func fail(_ message: String) {
            problem = message
            dismissNotification()
            Notifier.shared.notify(NotifyOptions(title: message, tone: .error))
        }

        /// These stay until answered: they come while the reader is busy with something else.
        private func show(_ options: NotifyOptions) {
            dismissNotification()
            let id = Notifier.shared.notify(options)
            Notifier.shared.hold(id)
            notification = id
        }

        private func dismissNotification() {
            if let notification { Notifier.shared.dismiss(notification) }
            notification = nil
        }

        #if DEBUG
            /// For screenshots (`-fake-update available|downloading|ready|current|failed`): nothing is fetched.
            func showFake(_ stage: String) {
                let update = AppUpdate(version: "1.0.700", build: 700, archive: URL(filePath: "/"), sha256: "")
                isEnabled = true
                switch stage {
                case "available":
                    state = .available(update)
                    announce(update)
                case "downloading": state = .downloading(update, 0.42)
                case "ready":
                    state = .ready(update, app: URL(filePath: "/"))
                    announceReady(update)
                case "failed":
                    state = .available(update)
                    fail("Could not download 1.0.700")
                default:
                    state = .upToDate
                    lastCheck = .now
                }
            }
        #endif
    }
#endif
