import DesignKit
import ReadingCore
import SwiftUI

/// What the window shows: setup, the first sync, or the app shell the
/// platform supplies. Also where the app-wide sheets, confirmation, sounds
/// and notifications are attached.
public struct RootView<Shell: View>: View {
    @Bindable var model: AppModel
    @ViewBuilder let shell: () -> Shell
    @Environment(\.scenePhase) private var scenePhase

    public init(model: AppModel, @ViewBuilder shell: @escaping () -> Shell) {
        self.model = model
        self.shell = shell
    }

    public var body: some View {
        screen
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            // No toasts on iPhone: failures are logged and the screen speaks for itself.
            .overlay { if !Theme.isPhone { NotificationHost() } }
            .preferredColorScheme(model.route.appearance ?? colorScheme)
            .onOpenURL { model.open($0) }
            .onChange(of: model.phase, initial: true) { if model.phase == .ready { model.enterReady() } }
            .onChange(of: model.library?.settings.sounds, initial: true) {
                Sounds.shared.enabled = model.library?.settings.sounds ?? true
            }
            .onChange(of: scenePhase) {
                guard model.phase == .ready else { return }
                if scenePhase == .active {
                    Task { await model.library?.syncNow() }
                } else {
                    model.review?.flushPending()
                }
            }
            #if os(iOS)
                .sheet(isPresented: $model.isCapturing) { CaptureSheet(model: model) }
                .sheet(isPresented: $model.isShowingSettings) { SettingsSheet(model: model) }
                .sheet(item: $model.browserLink) { SafariSheet(url: $0).ignoresSafeArea() }
            #endif
            .confirmDestructive(
                "Delete this item?", message: "Its notes and flashcards go with it. You can undo for a few seconds.",
                isPresented: Binding(
                    get: { model.deleteRequest != nil }, set: { if !$0 { model.deleteRequest = nil } })
            ) {
                if let id = model.deleteRequest { model.delete(id) }
            }
    }

    @ViewBuilder
    private var screen: some View {
        switch (model.route.name, model.phase) {
        case ("setup", _): WelcomeView(model: model)
        case ("first-sync", _): FirstSyncView()
        case (_, .needsConfig):
            EmptyState(
                title: "Not configured",
                description:
                    "This build has no server settings. Set RL_SUPABASE_URL, RL_SUPABASE_ANON_KEY, RL_API_BASE and RL_URL_SCHEME."
            )
        case (_, .starting): Color.clear
        case (_, .signedOut): WelcomeView(model: model)
        case (_, .firstSync): FirstSyncView()
        case (_, .ready): shell()
        }
    }

    private var colorScheme: ColorScheme? {
        switch model.library?.settings.theme {
        case .light: .light
        case .dark: .dark
        default: nil
        }
    }
}
