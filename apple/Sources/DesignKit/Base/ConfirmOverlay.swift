#if os(macOS)
    import SwiftUI

    @MainActor
    @Observable
    final class ConfirmState {
        var question: ConfirmQuestion
        /// The control that asked, in the overlay.
        var anchor = CGRect.zero
        var isShown = false

        init(question: ConfirmQuestion) { self.question = question }
    }

    /// The whole window while a question is open: the dim with a soft pool of light around the
    /// popover, and the popover.
    struct ConfirmOverlay: View {
        let state: ConfirmState
        @State private var contentSize = CGSize.zero
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            GeometryReader { window in
                let place = ConfirmPlacement(
                    anchor: state.anchor, content: contentSize, window: window.size, preferred: state.question.edge)
                let bubble = ConfirmBubble(edge: place.edge, arrow: place.arrow)
                ZStack(alignment: .topLeading) {
                    dim(around: place.light, in: window.size)
                    ConfirmContent(question: state.question)
                        .onGeometryChange(for: CGSize.self) {
                            $0.size
                        } action: {
                            contentSize = $0
                        }
                        .padding(place.arrowSide, ConfirmBubble.arrowLength)
                        // A wash on the glass, not its tint: a white tint turns the glass grey.
                        .background(Theme.confirmGlass, in: bubble)
                        .glassEffect(.regular, in: bubble)
                        .overlay { bubble.stroke(Theme.confirmEdge, lineWidth: 1).allowsHitTesting(false) }
                        .contentShape(bubble)
                        // Grows out of the control.
                        .scaleEffect(state.isShown || reduceMotion ? 1 : 0.85, anchor: place.tip)
                        .opacity(state.isShown ? 1 : 0)
                        .offset(x: place.frame.minX, y: place.frame.minY)
                        .accessibilityElement(children: .contain)
                        .accessibilityAddTraits(.isModal)
                }
            }
            .animation(
                state.isShown ? .spring(duration: 0.28, bounce: 0.18) : .easeOut(duration: 0.16), value: state.isShown
            )
            .allowsHitTesting(state.isShown)
            // Measured first, so that it grows from the right place.
            .onChange(of: contentSize) { before, _ in if before == .zero { state.isShown = true } }
        }

        /// Eased at both ends: a straight ramp shows where it starts and stops.
        private static let falloff: [Gradient.Stop] = (0...10).map { step in
            let t = Double(step) / 10
            let eased = t * t * (3 - 2 * t)
            return Gradient.Stop(color: Theme.spotlightGlow.mix(with: Theme.spotlightDim, by: eased), location: t)
        }

        private func dim(around center: CGPoint, in size: CGSize) -> some View {
            Rectangle()
                .fill(
                    RadialGradient(
                        stops: Self.falloff,
                        center: UnitPoint(x: center.x / max(size.width, 1), y: center.y / max(size.height, 1)),
                        startRadius: 40, endRadius: 320)
                )
                .opacity(state.isShown ? 1 : 0)
                .contentShape(Rectangle())
                .onTapGesture { state.question.onCancel() }
                .accessibilityHidden(true)
        }
    }

    /// Where the popover goes: beside its control on the side asked for, else under or over it, and
    /// inside the window. Only the arrow has to stay on the control.
    struct ConfirmPlacement {
        private static let margin: CGFloat = 4
        private static let gap: CGFloat = 2

        /// The popover with its arrow.
        let frame: CGRect
        /// The side of the control it is on.
        let edge: Edge
        /// Where along its side the arrow is.
        let arrow: CGFloat
        private let anchor: CGRect

        init(anchor: CGRect, content: CGSize, window: CGSize, preferred: Edge) {
            let length = ConfirmBubble.arrowLength
            let (margin, gap) = (Self.margin, Self.gap)
            // A row can be scrolled partly out of sight.
            let visible = anchor.intersection(CGRect(origin: .zero, size: window))
            let anchor = visible.isNull ? anchor : visible
            var edge = preferred
            if edge == .trailing, anchor.maxX + gap + length + content.width + margin > window.width { edge = .bottom }
            if edge == .bottom, anchor.maxY + gap + length + content.height + margin > window.height { edge = .top }
            func inside(_ start: CGFloat, _ size: CGFloat, _ room: CGFloat) -> CGFloat {
                max(margin, min(start, room - size - margin))
            }
            var frame = CGRect(origin: .zero, size: content)
            let along: CGFloat
            let side: CGFloat
            switch edge {
            case .leading, .trailing:
                frame.size.width += length
                frame.origin.x = edge == .trailing ? anchor.maxX + gap : anchor.minX - gap - frame.width
                frame.origin.y = inside(anchor.midY - frame.height / 2, frame.height, window.height)
                (along, side) = (anchor.midY - frame.minY, frame.height)
            case .top, .bottom:
                frame.size.height += length
                frame.origin.x = inside(anchor.midX - frame.width / 2, frame.width, window.width)
                frame.origin.y = edge == .bottom ? anchor.maxY + gap : anchor.minY - gap - frame.height
                (along, side) = (anchor.midX - frame.minX, frame.width)
            }
            self.frame = frame
            self.edge = edge
            self.anchor = anchor
            arrow = max(ConfirmBubble.arrowInset, min(along, side - ConfirmBubble.arrowInset))
        }

        /// The side of the popover its arrow is on: the one facing the control.
        var arrowSide: Edge.Set {
            switch edge {
            case .top: .bottom
            case .bottom: .top
            case .leading: .trailing
            case .trailing: .leading
            }
        }

        /// The arrow's point, in the popover.
        var tip: UnitPoint {
            switch edge {
            case .top: UnitPoint(x: arrow / max(frame.width, 1), y: 1)
            case .bottom: UnitPoint(x: arrow / max(frame.width, 1), y: 0)
            case .leading: UnitPoint(x: 1, y: arrow / max(frame.height, 1))
            case .trailing: UnitPoint(x: 0, y: arrow / max(frame.height, 1))
            }
        }

        /// The middle of the pool of light, between the popover and the end of its arrow.
        var light: CGPoint {
            CGPoint(
                x: (frame.midX + frame.minX + tip.x * frame.width) / 2,
                y: (frame.midY + frame.minY + tip.y * frame.height) / 2)
        }
    }

    /// A rounded rectangle with an arrow that flows out of one side, all inside the shape's rect.
    struct ConfirmBubble: Shape {
        static let arrowLength: CGFloat = 8
        private static let radius: CGFloat = 14
        private static let arrowHalfWidth: CGFloat = 8
        /// The nearest the arrow gets to a corner: its foot ends where the curve starts.
        static let arrowInset: CGFloat = 22

        /// The side of its control the bubble is on; the arrow is on the opposite side of the bubble.
        let edge: Edge
        let arrow: CGFloat

        func path(in rect: CGRect) -> Path {
            let length = Self.arrowLength
            var body = rect
            // Turns an arrow pointing up from the origin onto its side of the body.
            let place: CGAffineTransform
            switch edge {
            case .bottom:
                body = CGRect(x: rect.minX, y: rect.minY + length, width: rect.width, height: rect.height - length)
                place = CGAffineTransform(translationX: rect.minX + arrow, y: body.minY)
            case .top:
                body.size.height -= length
                place = CGAffineTransform(translationX: rect.minX + arrow, y: body.maxY).rotated(by: .pi)
            case .trailing:
                body = CGRect(x: rect.minX + length, y: rect.minY, width: rect.width - length, height: rect.height)
                place = CGAffineTransform(translationX: body.minX, y: rect.minY + arrow).rotated(by: -.pi / 2)
            case .leading:
                body.size.width -= length
                place = CGAffineTransform(translationX: body.maxX, y: rect.minY + arrow).rotated(by: .pi / 2)
            }
            return Path(roundedRect: body, cornerRadius: Self.radius, style: .circular)
                .union(Self.arrowPath.applying(place))
        }

        private static var arrowPath: Path {
            let (half, length) = (arrowHalfWidth, arrowLength)
            return Path { path in
                // A little into the body, so the two overlap.
                path.move(to: CGPoint(x: -half, y: 2))
                path.addLine(to: CGPoint(x: -half, y: 0))
                path.addCurve(
                    to: CGPoint(x: 0, y: -length), control1: CGPoint(x: -half * 0.5, y: 0),
                    control2: CGPoint(x: -half * 0.35, y: -length))
                path.addCurve(
                    to: CGPoint(x: half, y: 0), control1: CGPoint(x: half * 0.35, y: -length),
                    control2: CGPoint(x: half * 0.5, y: 0))
                path.addLine(to: CGPoint(x: half, y: 2))
                path.closeSubpath()
            }
        }
    }
#endif
