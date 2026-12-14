import SwiftUI

/// A key cap inside buttons, menus, the palette and the shortcuts list.
/// `onPrimary` is for sitting inside the accent button, where the neutral
/// fill would vanish.
public struct Kbd: View {
    public enum Variant: Sendable { case neutral, onPrimary }

    let keys: String
    var variant: Variant = .neutral

    public init(_ keys: String, variant: Variant = .neutral) {
        self.keys = keys
        self.variant = variant
    }

    public var body: some View {
        Text(keys)
            .textStyle(.micro, .medium)
            .foregroundStyle(variant == .neutral ? Theme.mutedForeground : Theme.primaryForeground.opacity(0.9))
            .padding(.horizontal, 4)
            .frame(minWidth: 18)
            .frame(height: 18)
            .background(
                variant == .neutral ? Theme.fg(0.07) : Theme.primaryForeground.opacity(0.15),
                in: Theme.shape(Theme.radiusControl - 5)
            )
            .fixedSize()
    }
}

/// A shortcut as separate key caps; "↓ or ⌃N" shows both, with "or" between.
public struct ShortcutKeys: View {
    let alternatives: [[String]]

    /// "⌘⇧P" becomes three caps; text without modifier symbols ("Space") is one.
    public init(_ shortcut: String) {
        alternatives = shortcut.components(separatedBy: " or ").map { keys in
            let hasModifier = keys.contains { "⌘⇧⌥⌃".contains($0) }
            return hasModifier ? keys.map(String.init) : [keys]
        }
    }

    public init(keys: [String]) { alternatives = [keys] }

    public var body: some View {
        HStack(spacing: 6) {
            ForEach(alternatives.indices, id: \.self) { index in
                if index > 0 { Text("or").textStyle(.small).foregroundStyle(Theme.mutedForeground) }
                HStack(spacing: 3) {
                    ForEach(alternatives[index].indices, id: \.self) { Kbd(alternatives[index][$0]) }
                }
            }
        }
    }
}

extension View {
    /// Hover hint on a single element: the system tooltip (Mac). Never the
    /// only place a label lives; iPhone has no hover, so it does nothing there.
    public func tooltip(_ text: String) -> some View {
        #if os(macOS)
            help(text)
        #else
            self
        #endif
    }
}
