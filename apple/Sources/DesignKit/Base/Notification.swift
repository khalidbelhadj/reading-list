import SwiftUI

public struct NotifyAction: Identifiable {
    public let id = UUID()
    public let label: String
    /// The one action that resolves the notification, in the foreground
    /// colour; everything else reads as quiet text.
    public var primary = false
    public var action: () -> Void = {}

    public init(label: String, primary: Bool = false, action: @escaping () -> Void = {}) {
        self.label = label
        self.primary = primary
        self.action = action
    }
}

public struct NotifyOptions {
    public enum Tone: Sendable { case standard, error }

    public var title: String
    public var description: String?
    /// The long version, behind "Show more": a request's full error, say.
    public var detail: String?
    public var icon: TablerIcon?
    public var iconColor: Color = Theme.mutedForeground
    /// Short trailing note beside the title: "2m ago", "Saved".
    public var meta: String?
    public var actions: [NotifyAction] = []
    public var tone: Tone = .standard
    public var duration: Double?

    public init(
        title: String, description: String? = nil, detail: String? = nil, icon: TablerIcon? = nil,
        iconColor: Color = Theme.mutedForeground, meta: String? = nil, actions: [NotifyAction] = [],
        tone: Tone = .standard, duration: Double? = nil
    ) {
        self.title = title
        self.description = description
        self.detail = detail
        self.icon = icon
        self.iconColor = iconColor
        self.meta = meta
        self.actions = actions
        self.tone = tone
        self.duration = duration
    }
}

/// The notification card (the app's toast): a frost surface, an icon, a
/// bold title with a quiet meta, a few lines of description (more behind
/// "Show more"), text-only actions (Undo, Retry), and a close in the corner.
/// Modelled on macOS notifications.
public struct NotificationCard: View {
    let options: NotifyOptions
    let onClose: () -> Void
    /// The reader opened the rest of the description: keep the card up.
    var onExpand: () -> Void = {}

    public init(options: NotifyOptions, onClose: @escaping () -> Void, onExpand: @escaping () -> Void = {}) {
        self.options = options
        self.onClose = onClose
        self.onExpand = onExpand
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let icon = options.icon {
                Icon(icon, size: 20)
                    .foregroundStyle(options.iconColor)
                    .frame(width: 32, height: 32)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(options.title)
                        .textStyle(.body, .medium)
                        .foregroundStyle(options.tone == .error ? Theme.destructive : Theme.foreground)
                        .lineLimit(1)
                    if let meta = options.meta {
                        Text(meta)
                            .textStyle(.small)
                            .foregroundStyle(Theme.mutedForeground)
                    }
                }
                if let description = options.description {
                    ExpandableText(description, detail: options.detail, onExpand: onExpand)
                }
                if !options.actions.isEmpty { actionRow }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .padding(.trailing, 24)
        .frame(maxWidth: 352, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            Button(action: onClose) { Icon(.x) }
                .buttonStyle(.kit(.ghost, .iconSm))
                .padding(10)
                .accessibilityLabel("Dismiss")
        }
        .frost()
    }

    private var actionRow: some View {
        HStack(spacing: 4) {
            ForEach(options.actions) { action in
                Button {
                    action.action()
                    onClose()
                } label: {
                    // On the text itself: the button style sets its own colour around it.
                    if action.primary {
                        Text(action.label).foregroundStyle(Theme.foreground)
                    } else {
                        Text(action.label)
                    }
                }
                .buttonStyle(.kit(.ghost, .sm))
            }
        }
        .padding(.top, 8)
        .padding(.leading, -8)
    }
}

/// Body text clamped to a few lines, with "Show more" when there is more:
/// the rest of the text, and the detail, which only shows expanded. The
/// full text is always laid out and the boxes around it animate between the
/// clamped and the full height, so opening reveals the rest smoothly.
private struct ExpandableText: View {
    let text: String
    var detail: String?
    var lines = 3
    var onExpand: () -> Void = {}
    @State private var expanded = false
    @State private var fullHeight: CGFloat = 0
    @State private var clampedHeight: CGFloat = 3 * 18

    init(_ text: String, detail: String? = nil, lines: Int = 3, onExpand: @escaping () -> Void = {}) {
        self.text = text
        self.detail = detail
        self.lines = lines
        self.onExpand = onExpand
    }

    private var truncated: Bool { detail != nil || fullHeight > clampedHeight + 0.5 }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text)
                .textStyle(.body)
                .foregroundStyle(Theme.mutedForeground)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    fullHeight = $0
                }
                .frame(maxHeight: expanded ? nil : clampedHeight, alignment: .top)
                .clipped()
                .background {
                    // The same text, clamped: how tall the first lines are.
                    Text(text)
                        .textStyle(.body)
                        .lineLimit(lines)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onGeometryChange(for: CGFloat.self) {
                            $0.size.height
                        } action: {
                            clampedHeight = $0
                        }
                        .hidden()
                }
            if let detail {
                Text(detail)
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                    .frame(maxHeight: expanded ? nil : 0, alignment: .top)
                    .clipped()
            }
            if truncated {
                TextLink(variant: .quiet, action: toggle) {
                    Text(expanded ? "Show less" : "Show more")
                }
                .textStyle(.small, .medium)
            }
        }
    }

    private func toggle() {
        withAnimation(Theme.layoutMotion) { expanded.toggle() }
        if expanded { onExpand() }
    }
}

/// Where notifications are posted from: `Notifier.shared.notify(...)`. An
/// error gets its sound here, the one place every failure passes through.
@MainActor
@Observable
public final class Notifier {
    public static let shared = Notifier()

    public struct Item: Identifiable {
        public let id: UUID
        let options: NotifyOptions
    }

    public private(set) var items: [Item] = []
    private var timers: [UUID: Task<Void, Never>] = [:]

    @discardableResult
    public func notify(_ options: NotifyOptions) -> UUID {
        if options.tone == .error { Sounds.shared.error() }
        let id = UUID()
        items.append(Item(id: id, options: options))
        let duration = options.duration ?? (options.actions.isEmpty ? 4 : 10)
        timers[id] = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            self?.dismiss(id)
        }
        return id
    }

    /// Keeps a notification up until it is closed: the reader is in it.
    public func hold(_ id: UUID) {
        timers[id]?.cancel()
        timers[id] = nil
    }

    public func dismiss(_ id: UUID) {
        timers[id]?.cancel()
        timers[id] = nil
        items.removeAll { $0.id == id }
    }
}

/// Host for notifications: bottom-right of the window on the Mac, along the
/// top on iPhone; newest last, four at most. Mount once per window over
/// everything else.
public struct NotificationHost: View {
    private var notifier = Notifier.shared

    public init() {}

    public var body: some View {
        VStack(alignment: Theme.isPhone ? .center : .trailing, spacing: 8) {
            ForEach(notifier.items.suffix(4)) { item in
                NotificationCard(
                    options: item.options, onClose: { notifier.dismiss(item.id) }, onExpand: { notifier.hold(item.id) }
                )
                .transition(.opacity.combined(with: .move(edge: Theme.isPhone ? .top : .bottom)))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Theme.isPhone ? .top : .bottomTrailing)
        .animation(Theme.layoutMotion, value: notifier.items.count)
    }
}
