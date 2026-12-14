import AuthenticationServices
import DesignKit
import ReadingCore
import SwiftUI

/// The first screen: the name, one line, and Continue with Google. On the
/// local stack the dev user's email and password sit quietly beneath.
struct WelcomeView: View {
    let model: AppModel
    @State private var authenticator = WebAuthenticator()
    @State private var email = DevUser.email
    @State private var password = DevUser.password
    @State private var isWorking = false
    @State private var errorText: String?

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(spacing: 8) {
                Text("Reading List")
                    .textStyle(.display, .semibold)
                    .tracking(-0.4)
                    .foregroundStyle(Theme.foreground)
                Text("Save links, take notes, remember them.")
                    .textStyle(.body)
                    .foregroundStyle(Theme.mutedForeground)
            }
            .padding(.bottom, 36)
            Button(action: continueWithGoogle) {
                HStack(spacing: 10) {
                    if isWorking {
                        ProgressView().controlSize(.small)
                    } else {
                        GoogleMark().frame(width: 18, height: 18)
                    }
                    Text("Continue with Google")
                }
            }
            .buttonStyle(.kit(.secondary, .lg))
            .frame(width: 280)
            .disabled(isWorking || model.session == nil)
            if let message = errorText ?? model.signInError {
                Text(message)
                    .textStyle(.small)
                    .foregroundStyle(Theme.destructive)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 280)
                    .padding(.top, 12)
            }
            Spacer(minLength: 0)
            #if DEBUG
                if model.session?.allowsPasswordSignIn == true { developerSignIn }
            #endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.pageMargin)
        .background(Theme.background)
    }

    #if DEBUG
        /// Debug builds pointed at the local stack only: the dev user, prefilled.
        private var developerSignIn: some View {
            VStack(spacing: 8) {
                Text("Developer sign-in").textStyle(.small).foregroundStyle(Theme.mutedForeground)
                SetupField(text: $email, placeholder: "Email", symbol: "envelope")
                SetupField(
                    text: $password, placeholder: "Password", symbol: "lock", isSecure: true,
                    onSubmit: signInAsDeveloper)
                Button(action: signInAsDeveloper) { Text("Sign in").frame(maxWidth: .infinity) }
                    .buttonStyle(.kit(.secondary, Theme.isPhone ? .lg : .md))
                    .disabled(isWorking)
            }
            .frame(maxWidth: 280)
            .padding(.bottom, 12)
        }
    #endif

    private func continueWithGoogle() {
        guard let session = model.session, let scheme = model.config?.urlScheme else { return }
        isWorking = true
        errorText = nil
        Task {
            defer { isWorking = false }
            do {
                let callback = try await authenticator.authenticate(
                    url: session.oauthSignInURL(), callbackScheme: scheme)
                await session.handleCallback(callback)
            } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
                return
            } catch {
                errorText = "Could not sign in. Try again."
            }
        }
    }

    #if DEBUG
        private func signInAsDeveloper() {
            isWorking = true
            errorText = nil
            Task {
                errorText = await model.signIn(email: email, password: password)
                isWorking = false
            }
        }
    #endif
}

/// The one moment there is nothing local to show: the first pull after
/// signing in. A quiet line, then straight into the app.
struct FirstSyncView: View {
    var body: some View {
        VStack(spacing: 20) {
            Text("Getting your reading list")
                .textStyle(.title, .medium)
                .foregroundStyle(Theme.foreground)
            ProgressLine().frame(width: 160)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }
}
