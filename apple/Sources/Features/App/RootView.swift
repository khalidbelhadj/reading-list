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
            // The Mac shell draws its own: its sidebar can show the desktop.
            .background { if Theme.isPhone || model.phase != .ready { Theme.background.ignoresSafeArea() } }
            // No toasts on iPhone: failures are logged and the screen speaks for itself.
            .overlay { if showsNotifications { NotificationHost() } }
            #if os(macOS)
                .tracksWindow(of: model)
            #endif
            .onOpenURL { model.open($0) }
            // Links to items on flashcards, which would otherwise go to the system.
            .environment(
                \.openURL,
                OpenURLAction { url in
                    guard let id = ItemLink.appItemID(from: url) else { return .systemAction }
                    model.followLink(to: id)
                    return .handled
                }
            )
            .onChange(of: model.core.openedUserId) {
                model.leaveLibrary()
                if model.phase == .ready { model.enterReady() }
            }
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
                .sheet(isPresented: isChoosingLists) {
                    ListPicker(model: model, itemIds: model.choosingListsFor)
                }
                .sheet(isPresented: $model.isReorderingLists) { ReorderListsSheet(model: model) }
                // The Mac asks from the item menu's button (`ItemMenu`).
                .confirmDestructive(
                    deletesList ? "Delete this list?" : "Delete this item?",
                    message: deletesList
                        ? "Its note and flashcards go with it. The items in it stay."
                        : "Its notes and flashcards go with it. You can undo for a few seconds.",
                    isPresented: Binding(
                        get: { model.deleteRequest != nil }, set: { if !$0 { model.deleteRequest = nil } })
                ) {
                    if let id = model.deleteRequest { model.delete(id) }
                }
            #else
                .overlay {
                    if !model.choosingListsFor.isEmpty {
                        ListPicker(model: model, itemIds: model.choosingListsFor)
                        .id(model.choosingListsFor)
                        .transition(.opacity)
                    }
                }
                .animation(.easeOut(duration: 0.14), value: model.choosingListsFor)
            #endif
    }

    #if os(iOS)
        private var deletesList: Bool { model.deleteRequest.flatMap { model.item($0) }?.isList == true }

        private var isChoosingLists: Binding<Bool> {
            Binding(
                get: { !model.choosingListsFor.isEmpty }, set: { if !$0 { model.choosingListsFor = [] } })
        }
    #endif

    /// In one window, the one in use.
    private var showsNotifications: Bool {
        #if os(macOS)
            model.core.windows.front == nil || model.core.windows.front === model
        #else
            false
        #endif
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
}
