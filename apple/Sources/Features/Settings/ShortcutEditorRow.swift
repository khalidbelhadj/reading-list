#if os(macOS)
    import DesignKit
    import SwiftUI

    /// One command on the Shortcuts page: its icon and name, and its keys on
    /// the right. Click to record new keys; a changed shortcut offers a way
    /// back to the built-in one.
    struct ShortcutEditorRow: View {
        let icon: TablerIcon?
        let title: String
        let keys: String?
        let isEditable: Bool
        let isRecording: Bool
        /// The keyboard's row in the list.
        var isCurrent = false
        /// Built-in keys, when these were changed: the reset button's hint.
        let resetTo: String?
        let message: String?
        let onRecord: () -> Void
        let onReset: () -> Void
        @State private var hovering = false

        var body: some View {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    Group {
                        if let icon { Icon(icon) } else { Color.clear }
                    }
                    .frame(width: 16, height: 16)
                    .foregroundStyle(Theme.mutedForeground)
                    Text(title).textStyle(.body).lineLimit(1)
                    Spacer(minLength: 8)
                    if let resetTo, !isRecording {
                        Button(action: onReset) { Icon(.arrowBackUp, size: 14) }
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.mutedForeground)
                            .tooltip(resetTo.isEmpty ? "Reset to none" : "Reset to \(resetTo)")
                            .accessibilityLabel("Reset")
                    }
                    trailing
                }
                .frame(height: 32)
                if let message {
                    Text(message)
                        .textStyle(.small)
                        .foregroundStyle(Theme.destructive)
                        .padding(.leading, 26)
                        .padding(.bottom, 6)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 12)
            .background(isRecording ? Theme.primary.opacity(0.08) : isCurrent ? Theme.fg(0.06) : .clear)
            .contentShape(Rectangle())
            .onHover { hovering = $0 && isEditable }
            .onTapGesture { if isEditable { onRecord() } }
            .animation(Theme.stateMotion, value: isRecording)
            .animation(Theme.stateMotion, value: message)
        }

        @ViewBuilder
        private var trailing: some View {
            if isRecording {
                Text("Type a shortcut")
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.primary)
                    .padding(.horizontal, 8)
                    .frame(height: 22)
                    .background(Theme.primary.opacity(0.12), in: Theme.shape(6))
            } else if let keys, !keys.isEmpty {
                ShortcutKeys(keys)
            } else if hovering {
                Text("Set shortcut").textStyle(.small).foregroundStyle(Theme.mutedForeground)
            }
        }
    }
#endif
