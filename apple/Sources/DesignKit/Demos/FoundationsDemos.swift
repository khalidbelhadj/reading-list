import SwiftUI

private struct Swatch: View {
    let name: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Theme.shape(6)
                .fill(color)
                .frame(width: 28, height: 20)
                .overlay(Theme.shape(6).strokeBorder(Theme.hairline, lineWidth: 1))
            Text(name)
                .textStyle(.small)
                .foregroundStyle(Theme.mutedForeground)
                .lineLimit(1)
        }
    }
}

private struct ColoursDemo: View {
    private let swatches: [(String, Color)] = [
        ("background", Theme.background), ("foreground", Theme.foreground),
        ("card", Theme.card), ("surface", Theme.surface),
        ("primary", Theme.primary), ("primary fg", Theme.primaryForeground),
        ("secondary", Theme.secondary), ("muted", Theme.muted),
        ("muted fg", Theme.mutedForeground), ("accent", Theme.accent),
        ("badge", Theme.badge), ("starred", Theme.starred),
        ("link", Theme.link), ("destructive", Theme.destructive),
        ("border", Theme.border), ("input", Theme.input), ("ring", Theme.ring),
    ]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .leading)], spacing: 10) {
            ForEach(swatches, id: \.0) { Swatch(name: $0.0, color: $0.1) }
        }
    }
}

private struct TypeDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Display, semibold").textStyle(.display, .semibold)
            Text("Heading, semibold").textStyle(.heading, .semibold)
            Text("Title, medium").textStyle(.title, .medium)
            Text("Body: the quick brown fox jumps over the lazy dog.").textStyle(.body)
            Text("Small, for meta").textStyle(.small).foregroundStyle(Theme.mutedForeground)
            Text("Micro, for key caps and group labels").textStyle(.micro, .medium).foregroundStyle(
                Theme.mutedForeground)
            Text("fn call(x: &dyn Shape) -> f64  // DM Mono").font(Typography.mono(Theme.isPhone ? 14 : 12))
        }
    }
}

private struct RadiiDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 16) {
                shape("control \(Int(Theme.radiusControl))", Theme.controlShape)
                shape("surface \(Int(Theme.radiusSurface))", Theme.surfaceShape)
                shape("capsule", Capsule())
            }
            VStack(alignment: .leading, spacing: 6) {
                ForEach([4, 8, 12, 16, 24], id: \.self) { value in
                    HStack(spacing: 10) {
                        Text("\(value)").textStyle(.small).monospacedDigit().frame(width: 24, alignment: .trailing)
                        Rectangle().fill(Theme.primary.opacity(0.5)).frame(width: CGFloat(value), height: 8)
                    }
                    .foregroundStyle(Theme.mutedForeground)
                }
            }
            Text(
                "Rows: \(Int(Theme.listRowHeight)) list, \(Int(Theme.isPhone ? 44 : Theme.sidebarRowHeight)) sidebar, round buttons \(Int(Theme.roundButtonSize)), page margin \(Int(Theme.pageMargin))."
            )
            .textStyle(.small)
            .foregroundStyle(Theme.mutedForeground)
        }
    }

    private func shape(_ name: String, _ shape: some Shape) -> some View {
        VStack(spacing: 6) {
            shape.fill(Theme.card).frame(width: 84, height: 56).overlay(shape.stroke(Theme.border, lineWidth: 1))
            Text(name).textStyle(.micro).foregroundStyle(Theme.mutedForeground)
        }
    }
}

private struct IconsDemo: View {
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 84))], spacing: 14) {
            ForEach(TablerIcon.allCases, id: \.self) { icon in
                VStack(spacing: 6) {
                    Icon(icon, size: 20)
                    Text(icon.rawValue)
                        .textStyle(.micro)
                        .foregroundStyle(Theme.mutedForeground)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

extension Demo {
    static let foundations: [Demo] = [
        Demo(
            "Colours", section: .foundations,
            description: "Every colour from globals.css as it resolves in the current appearance."
        ) { ColoursDemo() },
        Demo(
            "Type", section: .foundations,
            description: "Six styles in DM Sans, one mono. The Mac is dense (13 body); iPhone steps up (16 body)."
        ) { TypeDemo() },
        Demo(
            "Radii and spacing", section: .foundations,
            description: "Control and surface radii, the spacing steps, and the row heights."
        ) { RadiiDemo() },
        Demo(
            "Icons", section: .foundations,
            description: "The Tabler set, drawn from SVG so it takes the foreground colour on both platforms."
        ) { IconsDemo() },
    ]
}
