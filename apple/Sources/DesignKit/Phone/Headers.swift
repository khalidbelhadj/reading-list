import SwiftUI

/// A large left-aligned screen title (DM Sans display size), with an
/// optional line beneath it.
public struct LargeTitle: View {
    let title: String
    var subtitle: String?

    public init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .textStyle(.display, .semibold)
                .tracking(-0.4)
                .foregroundStyle(Theme.foreground)
            if let subtitle {
                Text(subtitle)
                    .textStyle(.body)
                    .foregroundStyle(Theme.mutedForeground)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The iPhone page's pinned top bar: the page's title, centred between
/// the shell's floating buttons. Used as a `safeAreaBar`, so the list
/// scrolls under it with the system's soft blur.
public struct PageTopBar: View {
    let title: String
    var subtitle: String?

    public init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .textStyle(.body, .semibold)
                .foregroundStyle(Theme.foreground)
            if let subtitle {
                Text(subtitle).textStyle(.micro).foregroundStyle(Theme.mutedForeground)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 72)
        .frame(maxWidth: .infinity, minHeight: 56)
    }
}

/// A collapsible section's header ("Starred" with a chevron): the label,
/// an optional count, and a chevron that turns when the section opens.
public struct CollapsibleSectionHeader: View {
    let title: String
    var icon: TablerIcon?
    var iconTint: Color?
    var count: Int?
    @Binding var expanded: Bool

    /// `iconTint` colours only the icon (Starred's gold star); without it the
    /// icon takes the header's muted colour.
    public init(
        _ title: String, icon: TablerIcon? = nil, iconTint: Color? = nil, count: Int? = nil,
        expanded: Binding<Bool>
    ) {
        self.title = title
        self.icon = icon
        self.iconTint = iconTint
        self.count = count
        _expanded = expanded
    }

    public var body: some View {
        Button {
            withAnimation(Theme.layoutMotion) { expanded.toggle() }
        } label: {
            HStack(spacing: 6) {
                if let icon {
                    Icon(icon, size: Theme.isPhone ? 16 : 13)
                        .foregroundStyle(iconTint ?? Theme.mutedForeground)
                }
                Text(title).textStyle(.small, .medium)
                if let count {
                    Text(String(count)).textStyle(.small).monospacedDigit().opacity(0.7)
                        .contentTransition(.numericText(value: Double(count)))
                        .animation(Theme.stateMotion, value: count)
                }
                Icon(.chevronRight, size: Theme.isPhone ? 16 : 12)
                    .rotationEffect(.degrees(expanded ? 90 : 0))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.mutedForeground)
            .frame(minHeight: Theme.isPhone ? 36 : 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
    }
}

/// A plain text row with generous height, for the side panel's lists: the
/// title, optionally a quiet line beneath, and nothing else.
public struct PlainRow: View {
    let title: String
    var subtitle: String?
    var selected = false

    public init(_ title: String, subtitle: String? = nil, selected: Bool = false) {
        self.title = title
        self.subtitle = subtitle
        self.selected = selected
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .textStyle(.body)
                .lineLimit(1)
            if let subtitle {
                Text(subtitle)
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(Theme.foreground)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .frame(minHeight: Theme.listRowHeight)
        .background(selected ? Theme.fg(0.07) : .clear, in: Theme.controlShape)
        .contentShape(Theme.controlShape)
    }
}
