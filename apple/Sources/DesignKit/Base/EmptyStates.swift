import SwiftUI

/// The block behind every empty, error and not-found moment: a title, a quiet
/// line of context, and optionally the one action that resolves it.
public struct EmptyState<Action: View>: View {
    public enum Tone: Sendable { case standard, error }
    public enum Alignment: Sendable { case start, center }

    let title: String
    var description: String?
    var tone: Tone = .standard
    var alignment: Alignment = .center
    @ViewBuilder var action: () -> Action

    public init(
        title: String, description: String? = nil, tone: Tone = .standard, alignment: Alignment = .center,
        @ViewBuilder action: @escaping () -> Action
    ) {
        self.title = title
        self.description = description
        self.tone = tone
        self.alignment = alignment
        self.action = action
    }

    public var body: some View {
        VStack(alignment: alignment == .center ? .center : .leading, spacing: 4) {
            Text(title)
                .textStyle(.body, .medium)
                .foregroundStyle(tone == .error ? Theme.destructive : Theme.foreground)
            if let description {
                Text(description)
                    .textStyle(.body)
                    .foregroundStyle(tone == .error ? Theme.destructive.opacity(0.7) : Theme.mutedForeground)
                    .frame(maxWidth: 320)
            }
            action().padding(.top, 12)
        }
        .multilineTextAlignment(alignment == .center ? .center : .leading)
    }
}

extension EmptyState where Action == EmptyView {
    public init(title: String, description: String? = nil, tone: Tone = .standard, alignment: Alignment = .center) {
        self.init(title: title, description: description, tone: tone, alignment: alignment, action: { EmptyView() })
    }
}

/// Title + faint description + actions, behind every empty, error and
/// not-found surface. Standalone pages use the lg size; embedded empty
/// states use sm.
public struct NonIdealState<Actions: View>: View {
    public enum Size: Sendable { case sm, lg }

    var title: String?
    var description: String?
    var tone: EmptyState<EmptyView>.Tone = .standard
    var alignment: EmptyState<EmptyView>.Alignment = .start
    var size: Size = .lg
    @ViewBuilder var actions: () -> Actions

    public init(
        title: String? = nil, description: String? = nil, tone: EmptyState<EmptyView>.Tone = .standard,
        alignment: EmptyState<EmptyView>.Alignment = .start, size: Size = .lg,
        @ViewBuilder actions: @escaping () -> Actions
    ) {
        self.title = title
        self.description = description
        self.tone = tone
        self.alignment = alignment
        self.size = size
        self.actions = actions
    }

    public var body: some View {
        let isError = tone == .error
        VStack(alignment: alignment == .center ? .center : .leading, spacing: 16) {
            VStack(alignment: alignment == .center ? .center : .leading, spacing: 4) {
                if let title {
                    Text(title)
                        .textStyle(size == .lg ? .title : .body)
                        .foregroundStyle(isError ? Theme.destructive : Theme.foreground)
                }
                if let description {
                    Text(description)
                        .textStyle(.body)
                        .foregroundStyle(isError ? Theme.destructive.opacity(0.7) : Theme.mutedForeground)
                }
            }
            if Theme.isPhone {
                // Stacked full width, within thumb reach.
                VStack(spacing: 8) { actions() }
                    .environment(\.buttonFillsWidth, true)
                    .padding(.top, 8)
            } else {
                HStack(spacing: 8) { actions() }
            }
        }
        .frame(maxWidth: 448, alignment: alignment == .center ? .center : .leading)
        .multilineTextAlignment(alignment == .center ? .center : .leading)
    }
}
