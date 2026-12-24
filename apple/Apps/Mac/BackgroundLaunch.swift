import AppKit

/// Keeps a debug launch out of the way (`-background`): no Dock icon, no
/// focus, and windows that sit behind every other app's and ignore the mouse.
/// `scripts/shot.sh` uses it so screenshots don't interrupt whoever is at the Mac.
@MainActor
enum BackgroundLaunch {
    static func install() {
        let center = NotificationCenter.default
        center.addObserver(forName: NSApplication.willFinishLaunchingNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { _ = NSApp.setActivationPolicy(.accessory) }
        }
        // Every pass of the event loop, so a window opened later (Settings) is caught too.
        center.addObserver(forName: NSApplication.didUpdateNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { sendWindowsBack() }
        }
    }

    private static func sendWindowsBack() {
        for window in NSApp.windows where window.level == .normal {
            window.level = NSWindow.Level(rawValue: NSWindow.Level.normal.rawValue - 1)
            window.ignoresMouseEvents = true
        }
    }
}
