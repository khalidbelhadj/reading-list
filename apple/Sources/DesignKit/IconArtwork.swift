import SwiftUI

/// An SVG icon parsed into drawable layers. Tabler icons are one viewBox of
/// 24 with `<path>` elements only, either stroked outlines or filled
/// glyphs, so a path parser is all the "SVG support" the kit needs and it
/// draws identically on macOS and iOS.
struct IconArtwork: Sendable {
    struct Layer: Sendable {
        var path: Path
        var fill: Bool
        var stroke: Bool
        var strokeWidth: CGFloat
    }

    var layers: [Layer]

    init(svg: String) {
        let rootTag = Self.tags(named: "svg", in: svg).first ?? ""
        let rootFill = Self.attribute("fill", in: rootTag) ?? "none"
        let rootStroke = Self.attribute("stroke", in: rootTag) ?? "none"
        let rootWidth = Self.attribute("stroke-width", in: rootTag).flatMap(Double.init) ?? 2
        layers = Self.tags(named: "path", in: svg).compactMap { tag in
            guard let data = Self.attribute("d", in: tag) else { return nil }
            let fill = (Self.attribute("fill", in: tag) ?? rootFill) != "none"
            let stroke = (Self.attribute("stroke", in: tag) ?? rootStroke) != "none"
            guard fill || stroke else { return nil }
            let width = Self.attribute("stroke-width", in: tag).flatMap(Double.init) ?? rootWidth
            return Layer(path: SVGPath.parse(data), fill: fill, stroke: stroke, strokeWidth: CGFloat(width))
        }
    }

    private static func tags(named name: String, in svg: String) -> [String] {
        var result: [String] = []
        var rest = Substring(svg)
        while let start = rest.range(of: "<\(name)") {
            rest = rest[start.lowerBound...]
            guard let end = rest.firstIndex(of: ">") else { break }
            result.append(String(rest[..<end]))
            rest = rest[end...]
        }
        return result
    }

    private static func attribute(_ name: String, in tag: String) -> String? {
        guard let start = tag.range(of: " \(name)=\"") else { return nil }
        let rest = tag[start.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        return String(rest[..<end])
    }

    /// Draws the layers scaled from the 24 unit viewBox into `size`.
    func draw(in context: inout GraphicsContext, size: CGSize) {
        let scale = min(size.width, size.height) / 24
        let transform = CGAffineTransform(scaleX: scale, y: scale)
        for layer in layers {
            let path = layer.path.applying(transform)
            if layer.fill { context.fill(path, with: .foreground) }
            if layer.stroke {
                let style = StrokeStyle(lineWidth: layer.strokeWidth * scale, lineCap: .round, lineJoin: .round)
                context.stroke(path, with: .foreground, style: style)
            }
        }
    }
}

/// Parses the `d` attribute of an SVG path into a SwiftUI `Path`.
enum SVGPath {
    static func parse(_ data: String) -> Path {
        var reader = PathReader(characters: Array(data))
        return reader.run()
    }
}

private struct PathReader {
    let characters: [Character]
    var index = 0
    var path = Path()
    var current = CGPoint.zero
    var subpathStart = CGPoint.zero
    var lastControl: CGPoint?
    var lastQuadControl: CGPoint?

    init(characters: [Character]) { self.characters = characters }

    mutating func run() -> Path {
        var command: Character = "M"
        while true {
            skipSeparators()
            guard index < characters.count else { break }
            if characters[index].isLetter {
                command = characters[index]
                index += 1
                if command == "z" || command == "Z" {
                    path.closeSubpath()
                    current = subpathStart
                    continue
                }
            } else if command == "M" || command == "m" {
                command = command == "M" ? "L" : "l"
            }
            guard apply(command) else { break }
        }
        return path
    }

    private mutating func skipSeparators() {
        while index < characters.count,
            characters[index] == " " || characters[index] == "," || characters[index] == "\n"
        {
            index += 1
        }
    }

    private mutating func number() -> CGFloat? {
        skipSeparators()
        let start = index
        var seenDot = false
        var seenExponent = false
        while index < characters.count {
            let char = characters[index]
            if char.isNumber {
                index += 1
            } else if (char == "-" || char == "+") && (index == start || "eE".contains(characters[index - 1])) {
                index += 1
            } else if char == "." && !seenDot && !seenExponent {
                seenDot = true
                index += 1
            } else if (char == "e" || char == "E") && index > start && !seenExponent {
                seenExponent = true
                index += 1
            } else {
                break
            }
        }
        guard index > start, let value = Double(String(characters[start..<index])) else { return nil }
        return CGFloat(value)
    }

    /// Arc flags are single characters and may not be separated from what follows.
    private mutating func flag() -> Bool? {
        skipSeparators()
        guard index < characters.count, characters[index] == "0" || characters[index] == "1" else { return nil }
        index += 1
        return characters[index - 1] == "1"
    }

    private mutating func numbers(_ count: Int) -> [CGFloat]? {
        var values: [CGFloat] = []
        for _ in 0..<count {
            guard let value = number() else { return nil }
            values.append(value)
        }
        return values
    }

    private mutating func apply(_ command: Character) -> Bool {
        let relative = command.isLowercase
        let origin = relative ? current : .zero
        switch command.uppercased() {
        case "M", "L": return lineOrMove(command, origin: origin)
        case "H":
            guard let x = number() else { return false }
            return line(to: CGPoint(x: (relative ? current.x : 0) + x, y: current.y))
        case "V":
            guard let y = number() else { return false }
            return line(to: CGPoint(x: current.x, y: (relative ? current.y : 0) + y))
        case "C", "S": return cubic(command, origin: origin)
        case "Q", "T": return quad(command, origin: origin)
        case "A": return arc(origin: origin)
        default: return false
        }
    }

    private mutating func line(to point: CGPoint) -> Bool {
        path.addLine(to: point)
        current = point
        lastControl = nil
        lastQuadControl = nil
        return true
    }

    private mutating func lineOrMove(_ command: Character, origin: CGPoint) -> Bool {
        guard let v = numbers(2) else { return false }
        let point = CGPoint(x: origin.x + v[0], y: origin.y + v[1])
        if command.uppercased() == "M" {
            path.move(to: point)
            current = point
            subpathStart = point
            lastControl = nil
            lastQuadControl = nil
            return true
        }
        return line(to: point)
    }

    private mutating func cubic(_ command: Character, origin: CGPoint) -> Bool {
        let smooth = command.uppercased() == "S"
        guard let v = numbers(smooth ? 4 : 6) else { return false }
        let first: CGPoint
        let rest: ArraySlice<CGFloat>
        if smooth {
            first = lastControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
            rest = v[0...]
        } else {
            first = CGPoint(x: origin.x + v[0], y: origin.y + v[1])
            rest = v[2...]
        }
        let second = CGPoint(x: origin.x + rest[rest.startIndex], y: origin.y + rest[rest.startIndex + 1])
        let end = CGPoint(x: origin.x + rest[rest.startIndex + 2], y: origin.y + rest[rest.startIndex + 3])
        path.addCurve(to: end, control1: first, control2: second)
        current = end
        lastControl = second
        lastQuadControl = nil
        return true
    }

    private mutating func quad(_ command: Character, origin: CGPoint) -> Bool {
        let smooth = command.uppercased() == "T"
        guard let v = numbers(smooth ? 2 : 4) else { return false }
        let control: CGPoint
        if smooth {
            control = lastQuadControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
        } else {
            control = CGPoint(x: origin.x + v[0], y: origin.y + v[1])
        }
        let end = CGPoint(x: origin.x + v[v.count - 2], y: origin.y + v[v.count - 1])
        path.addQuadCurve(to: end, control: control)
        current = end
        lastQuadControl = control
        lastControl = nil
        return true
    }

    private mutating func arc(origin: CGPoint) -> Bool {
        guard let radii = numbers(3), let large = flag(), let sweep = flag(), let end = numbers(2) else { return false }
        let target = CGPoint(x: origin.x + end[0], y: origin.y + end[1])
        let curves = SVGArc.cubics(
            from: current, to: target, radii: CGSize(width: radii[0], height: radii[1]),
            rotation: radii[2], large: large, sweep: sweep)
        for curve in curves { path.addCurve(to: curve.end, control1: curve.control1, control2: curve.control2) }
        if curves.isEmpty { path.addLine(to: target) }
        current = target
        lastControl = nil
        lastQuadControl = nil
        return true
    }
}

/// SVG elliptical arcs as cubic Béziers (the endpoint to centre conversion
/// from the SVG implementation notes).
enum SVGArc {
    struct Cubic {
        var control1: CGPoint
        var control2: CGPoint
        var end: CGPoint
    }

    static func cubics(
        from start: CGPoint, to end: CGPoint, radii: CGSize, rotation degrees: CGFloat, large: Bool, sweep: Bool
    ) -> [Cubic] {
        var rx = abs(radii.width)
        var ry = abs(radii.height)
        guard rx > 0, ry > 0, start != end else { return [] }
        let phi = degrees * .pi / 180
        let cosPhi = cos(phi)
        let sinPhi = sin(phi)
        let dx = (start.x - end.x) / 2
        let dy = (start.y - end.y) / 2
        let x1 = cosPhi * dx + sinPhi * dy
        let y1 = -sinPhi * dx + cosPhi * dy
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 {
            rx *= lambda.squareRoot()
            ry *= lambda.squareRoot()
        }
        let numerator = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let denominator = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var factor = (max(0, numerator / denominator)).squareRoot()
        if large == sweep { factor = -factor }
        let cxPrime = factor * rx * y1 / ry
        let cyPrime = -factor * ry * x1 / rx
        let cx = cosPhi * cxPrime - sinPhi * cyPrime + (start.x + end.x) / 2
        let cy = sinPhi * cxPrime + cosPhi * cyPrime + (start.y + end.y) / 2
        let startAngle = atan2((y1 - cyPrime) / ry, (x1 - cxPrime) / rx)
        var delta = atan2((-y1 - cyPrime) / ry, (-x1 - cxPrime) / rx) - startAngle
        if sweep, delta < 0 { delta += 2 * .pi }
        if !sweep, delta > 0 { delta -= 2 * .pi }
        let segments = max(1, Int((abs(delta) / (.pi / 2)).rounded(.up)))
        let step = delta / CGFloat(segments)
        let alpha = 4 / 3 * tan(step / 4)
        func point(_ angle: CGFloat, _ derivative: Bool) -> CGPoint {
            let ex = derivative ? -rx * sin(angle) : rx * cos(angle)
            let ey = derivative ? ry * cos(angle) : ry * sin(angle)
            let x = cosPhi * ex - sinPhi * ey
            let y = sinPhi * ex + cosPhi * ey
            return derivative ? CGPoint(x: x, y: y) : CGPoint(x: x + cx, y: y + cy)
        }
        return (0..<segments).map { segment in
            let a1 = startAngle + CGFloat(segment) * step
            let a2 = a1 + step
            let p1 = point(a1, false)
            let p2 = point(a2, false)
            let d1 = point(a1, true)
            let d2 = point(a2, true)
            return Cubic(
                control1: CGPoint(x: p1.x + alpha * d1.x, y: p1.y + alpha * d1.y),
                control2: CGPoint(x: p2.x - alpha * d2.x, y: p2.y - alpha * d2.y),
                end: p2)
        }
    }
}
