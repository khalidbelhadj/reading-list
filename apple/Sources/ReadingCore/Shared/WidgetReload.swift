import Foundation

#if canImport(WidgetKit)
    import WidgetKit
#endif

/// Asks the system to rebuild the app's widgets and controls. Trailing
/// debounce, because the database observation fires on every keystroke of
/// a note and a widget only needs the settled state.
public enum WidgetReload {
    private static let pause: Duration = .seconds(2)
    private static let pending = PendingReload()

    public static func request() {
        Task { await pending.schedule() }
    }

    /// Straight away, for a short-lived process (an intent) that would be
    /// gone before the pause ended.
    public static func requestNow() {
        #if canImport(WidgetKit)
            WidgetCenter.shared.reloadAllTimelines()
            if #available(iOS 18, macOS 26, *) { ControlCenter.shared.reloadAllControls() }
        #endif
    }

    private actor PendingReload {
        private var task: Task<Void, Never>?

        func schedule() {
            task?.cancel()
            task = Task {
                try? await Task.sleep(for: WidgetReload.pause)
                guard !Task.isCancelled else { return }
                WidgetReload.requestNow()
            }
        }
    }
}
