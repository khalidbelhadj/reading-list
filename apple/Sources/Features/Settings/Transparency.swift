#if os(macOS)
    import AppKit
    import Observation

    /// How see-through the app's glass is: the system's own setting (System
    /// Settings, Appearance) until the slider in Settings overrides it on this Mac.
    ///
    /// macOS keeps its setting as a tint, 0 clear to 1 tinted, in the global
    /// defaults, and AppKit reads it through the app's own defaults first. So the
    /// override is the same key in the app's domain, and every glass control
    /// follows it without knowing. See "Transparency" in docs/decisions.md.
    @MainActor
    @Observable
    public final class Transparency {
        static let tintKey = "NSGlassTintAmount"
        /// What AppKit draws when the system's setting was never touched.
        private static let untouchedTint = 0.5

        /// 0 is the most solid the system draws glass, 1 the clearest.
        public private(set) var amount = 0.5
        /// The slider was moved here, so the system's setting no longer counts.
        public private(set) var isOverridden = false
        private var systemAmount = 0.5

        // The system draws sidebar glass the same at any tint, so an override moves the
        // main window's sidebar itself: below the system's setting its solid colour covers
        // the glass, above it the page behind the glass goes, and the desktop comes
        // through the frost. The frost stays, to keep the text on it readable.

        /// The solid colour over a sidebar's glass while the slider is below the system's setting.
        public var sidebarSolidity: Double { isOverridden ? max(0, 1 - amount / anchor) : 0 }
        /// How much of the page is left behind the main window's sidebar glass.
        public var sidebarPage: Double {
            isOverridden ? min(1, (1 - amount) / (1 - anchor)) : 1
        }

        /// Where the sidebar looks as the system draws it. Capped, so there is room to go
        /// clearer even when the system's own setting is near its clearest.
        private var anchor: Double { min(max(systemAmount, 0.1), 0.6) }

        private let defaults: UserDefaults
        private let domain: String
        private let systemTint: @MainActor () -> Double?

        init(
            defaults: UserDefaults = .standard, domain: String = Bundle.main.bundleIdentifier ?? "",
            systemTint: @escaping @MainActor () -> Double? = Transparency.readSystemTint
        ) {
            self.defaults = defaults
            self.domain = domain
            self.systemTint = systemTint
            refresh()
        }

        /// Reads both settings again: the system's may have changed while another app was in front.
        public func refresh() {
            // The app's own domain: plain reads fall through to the global one.
            let override = (defaults.persistentDomain(forName: domain)?[Self.tintKey] as? NSNumber)?.doubleValue
            let system = 1 - Self.clamped(systemTint() ?? Self.untouchedTint)
            let current = override.map { 1 - Self.clamped($0) } ?? system
            if systemAmount != system { systemAmount = system }
            if isOverridden != (override != nil) { isOverridden = override != nil }
            if amount != current { amount = current }
        }

        func set(_ newAmount: Double) {
            // Whole percents: a drag reports far finer steps, and each one redraws all the glass.
            let rounded = (Self.clamped(newAmount) * 100).rounded() / 100
            guard !isOverridden || rounded != amount else { return }
            defaults.set(1 - rounded, forKey: Self.tintKey)
            isOverridden = true
            amount = rounded
            redrawGlass()
        }

        func matchSystem() {
            defaults.removeObject(forKey: Self.tintKey)
            refresh()
            redrawGlass()
        }

        /// Glass on screen reads the tint again when the display options change;
        /// a changed default alone waits for the next launch. Posted in this app only.
        private func redrawGlass() {
            NSWorkspace.shared.notificationCenter.post(
                name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: NSWorkspace.shared)
        }

        private static func clamped(_ value: Double) -> Double { min(max(value, 0), 1) }

        private static func readSystemTint() -> Double? {
            CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
            let value = CFPreferencesCopyValue(
                tintKey as CFString, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
            return (value as? NSNumber)?.doubleValue
        }
    }
#endif
