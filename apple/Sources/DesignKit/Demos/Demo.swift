import SwiftUI

/// What every kit component ships with: the board renders `content` under
/// the component's title. Keep demos exhaustive (every variant, size and
/// state), since the board is where a component is judged before it is used.
@MainActor
struct Demo: Identifiable {
    enum Section: String, CaseIterable {
        case foundations = "Foundations"
        case base = "Base"
        case app = "App"
        case iPhone = "iPhone"
    }

    let id: String
    let title: String
    let description: String
    let section: Section
    let content: () -> AnyView

    init<Content: View>(
        _ title: String, section: Section = .base, description: String, @ViewBuilder content: @escaping () -> Content
    ) {
        self.id = Demo.slug(title)
        self.title = title
        self.description = description
        self.section = section
        self.content = { AnyView(content()) }
    }

    /// The name `-screen design:<name>` takes: the title, lower case, dashed.
    static func slug(_ title: String) -> String {
        var slug = ""
        var pendingDash = false
        for scalar in title.lowercased().unicodeScalars {
            if scalar.properties.isAlphabetic || scalar.properties.numericType != nil {
                if pendingDash, !slug.isEmpty { slug.append("-") }
                slug.unicodeScalars.append(scalar)
                pendingDash = false
            } else {
                pendingDash = true
            }
        }
        return slug
    }
}

/// A labelled row of examples ("Variants", "Sizes").
struct DemoRow<Content: View>: View {
    let label: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .textStyle(.small)
                .foregroundStyle(Theme.mutedForeground)
            HStack(spacing: 8) { content() }
        }
    }
}

/// The busy backdrop the glass demos sit on (the wallpaper stand-in).
struct DemoBackdrop: View {
    var body: some View {
        ZStack {
            Theme.dynamic(oklch(0.93, 0.02, 80), oklch(0.3, 0.03, 80))
            RadialGradient(
                colors: [Theme.dynamic(oklch(0.78, 0.12, 60), oklch(0.5, 0.12, 60)), .clear],
                center: UnitPoint(x: 0.2, y: 0.1), startRadius: 0, endRadius: 420)
            RadialGradient(
                colors: [Theme.dynamic(oklch(0.7, 0.1, 128), oklch(0.45, 0.1, 128)), .clear],
                center: UnitPoint(x: 0.85, y: 0.8), startRadius: 0, endRadius: 360)
        }
    }
}

extension View {
    /// Sits the view on the demo backdrop, for anything that is glass.
    func onBackdrop(padding: CGFloat = 12) -> some View {
        self.padding(padding)
            .background { DemoBackdrop().clipShape(Theme.surfaceShape) }
    }
}
