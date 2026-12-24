#if os(macOS)
    import SwiftUI

    extension View {
        /// The Mac's quick confirmation: a glass popover whose arrow points at the control that
        /// asked, kept inside the window, while the rest of the window dims. Return confirms;
        /// Escape or a click anywhere else cancels.
        public func confirmPopover(
            _ title: String, detail: String? = nil, icon: TablerIcon? = nil, actionTitle: String,
            isPresented: Binding<Bool>, arrowEdge: Edge = .bottom, action: @escaping () -> Void
        ) -> some View {
            background {
                ConfirmAnchor(
                    question: isPresented.wrappedValue
                        ? ConfirmQuestion(
                            title: title, detail: detail, icon: icon, actionTitle: actionTitle, edge: arrowEdge,
                            onCancel: { isPresented.wrappedValue = false },
                            onConfirm: {
                                isPresented.wrappedValue = false
                                action()
                            }) : nil)
            }
        }
    }

    struct ConfirmQuestion {
        let title: String
        let detail: String?
        let icon: TablerIcon?
        let actionTitle: String
        /// The side of its control the popover is on, when it fits there.
        let edge: Edge
        let onCancel: () -> Void
        let onConfirm: () -> Void
    }

    /// What the popover says, without its glass.
    struct ConfirmContent: View {
        let question: ConfirmQuestion

        var body: some View {
            VStack(spacing: 12) {
                VStack(spacing: 4) {
                    Text(question.title)
                        .textStyle(.body, .semibold)
                        .foregroundStyle(Theme.foreground)
                    if let detail = question.detail {
                        HStack(spacing: 5) {
                            if let icon = question.icon { Icon(icon, size: 14) }
                            Text(detail).textStyle(.body)
                        }
                        .foregroundStyle(Theme.mutedForeground)
                    }
                }
                .lineLimit(1)
                .padding(.horizontal, 6)
                HStack(spacing: 6) {
                    Button("Cancel", action: question.onCancel)
                        .buttonStyle(ConfirmButtonStyle(label: Theme.foreground, tint: Theme.foreground, fill: 0.1))
                    Button(question.actionTitle, action: question.onConfirm)
                        .buttonStyle(
                            ConfirmButtonStyle(
                                label: Theme.destructiveLabel, tint: Theme.destructive, fill: 0.18))
                }
            }
            .padding(10)
            .padding(.top, 2)
            .frame(minWidth: 216)
            .fixedSize()
        }
    }

    /// Two equal capsules, each a wash of its own colour, so the glass shows through both.
    private struct ConfirmButtonStyle: ButtonStyle {
        let label: Color
        let tint: Color
        let fill: Double

        func makeBody(configuration: Configuration) -> some View {
            ConfirmButtonBody(configuration: configuration, label: label, tint: tint, fill: fill)
        }
    }

    private struct ConfirmButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let label: Color
        let tint: Color
        let fill: Double
        @State private var hovering = false

        var body: some View {
            configuration.label
                .textStyle(.body, .medium)
                .foregroundStyle(label)
                .frame(maxWidth: .infinity)
                .frame(height: 26)
                .background(tint.opacity(fill + (configuration.isPressed ? 0.12 : hovering ? 0.06 : 0)), in: Capsule())
                .contentShape(Capsule())
                .onHover { hovering = $0 }
                .animation(Theme.stateMotion, value: hovering)
        }
    }
#endif
