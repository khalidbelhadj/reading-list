import Foundation
import OSLog
import Observation
import Supabase

/// A signed-in user and what is needed to talk for them.
public struct Account: Sendable {
    public let userId: String
    public let email: String?
    public let client: SupabaseClient
    /// Stamped on this device's API calls; the Realtime echo carries it back.
    public let syncOrigin: String
}

/// The Supabase session: restored at launch, Google through the system
/// browser, or email and password against the local stack.
@MainActor
@Observable
public final class Session {
    public enum State {
        case unknown
        case signedOut
        case signedIn(Account)
    }

    public private(set) var state: State = .unknown
    /// The last sign-in round trip that failed, for the sign-in screen.
    public private(set) var signInError: String?
    public let config: AppConfig
    public let client: SupabaseClient
    /// Email and password is only for the local stack's dev user.
    public var allowsPasswordSignIn: Bool { config.isLocal }

    private static let syncOriginKey = "sync-origin-id"
    private static let logger = Logger(subsystem: "com.khalidbelhadj.readinglist", category: "session")
    private var watcher: Task<Void, Never>?

    public init(config: AppConfig) {
        self.config = config
        // The saved session is announced at once, before the network confirms
        // it, so the app opens signed in.
        #if DEBUG
            let storage: any AuthLocalStorage = FileAuthStorage.inApplicationSupport(
                scope: config.supabaseURL.host ?? "default")
            let options = SupabaseClientOptions(auth: .init(storage: storage, emitLocalSessionAsInitialSession: true))
        #else
            let options = SupabaseClientOptions(auth: .init(emitLocalSessionAsInitialSession: true))
        #endif
        client = SupabaseClient(supabaseURL: config.supabaseURL, supabaseKey: config.supabaseAnonKey, options: options)
    }

    /// Restores the saved session, then follows every change to it.
    public func start() {
        guard watcher == nil else { return }
        watcher = Task { [weak self] in
            guard let self else { return }
            for await change in client.auth.authStateChanges {
                apply(change.event, change.session)
            }
        }
    }

    private func apply(_ event: AuthChangeEvent, _ session: Supabase.Session?) {
        switch event {
        case .initialSession, .signedIn, .tokenRefreshed, .userUpdated:
            guard let session else {
                signedOut()
                return
            }
            if case .signedIn(let account) = state, account.userId == session.user.id.uuidString.lowercased() { return }
            state = .signedIn(account(for: session))
        case .signedOut:
            signedOut()
        default:
            break
        }
    }

    private func signedOut() {
        state = .signedOut
        SharedState.app.currentUserId = nil
    }

    private func account(for session: Supabase.Session) -> Account {
        let defaults = UserDefaults.standard
        let origin = defaults.string(forKey: Self.syncOriginKey) ?? UUID().uuidString.lowercased()
        defaults.set(origin, forKey: Self.syncOriginKey)
        return Account(
            userId: session.user.id.uuidString.lowercased(), email: session.user.email, client: client,
            syncOrigin: origin)
    }

    /// The url to open in the system browser for Google. Each call makes a
    /// fresh PKCE verifier, which only the code from that url can redeem.
    public func oauthSignInURL() throws -> URL {
        try client.auth.getOAuthSignInURL(provider: .google, redirectTo: config.authCallbackURL)
    }

    /// The browser came back: `<scheme>://auth/callback?code=…` completes the
    /// exchange.
    public func handleCallback(_ url: URL) async {
        guard url.host == "auth", url.path == "/callback" else { return }
        signInError = nil
        do {
            _ = try await client.auth.session(from: url)
        } catch {
            Self.logger.error("callback failed: \(String(describing: error), privacy: .public)")
            signInError = error.localizedDescription
        }
    }

    public func signIn(email: String, password: String) async throws {
        _ = try await client.auth.signIn(email: email, password: password)
    }

    /// `everywhere` also ends the session on every other device.
    public func signOut(everywhere: Bool) async {
        do {
            try await client.auth.signOut(scope: everywhere ? .global : .local)
        } catch {
            Self.logger.error("sign out failed: \(String(describing: error), privacy: .public)")
        }
        signedOut()
    }
}
