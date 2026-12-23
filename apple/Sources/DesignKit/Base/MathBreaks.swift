import Foundation

/// Splits a long inline formula where TeX would let the line break: after a
/// relation or a binary operator that is not inside braces, delimiters or an
/// environment. The pieces, drawn one after another, look like the whole.
enum MathBreaks {
    private static let operators: Set<String> = [
        "=", "<", ">", "+", "-", "\\le", "\\leq", "\\ge", "\\geq", "\\ne", "\\neq", "\\approx", "\\sim", "\\equiv",
        "\\to", "\\rightarrow", "\\Rightarrow", "\\implies", "\\iff", "\\in", "\\subset", "\\subseteq", "\\cdot",
        "\\times",
        "\\pm", "\\cup", "\\cap", "\\land", "\\lor", "\\mapsto", "\\propto",
    ]

    static func pieces(of latex: String) -> [String] {
        var pieces: [String] = []
        var current = ""
        var depth = 0
        var previous = ""
        for token in tokens(of: latex) {
            current += token
            let trimmed = token.trimmingCharacters(in: .whitespaces)
            switch trimmed {
            case "{", "\\left", "\\begin": depth += 1
            case "}", "\\right", "\\end": depth -= 1
            default: break
            }
            // A sign (at the start, or after another operator) and a script ("x^+") are not breaks.
            let isBinary = !previous.isEmpty && !operators.contains(previous) && !["^", "_", "("].contains(previous)
            if depth == 0, operators.contains(trimmed), isBinary {
                // The empty group keeps the operator's space on its right.
                pieces.append(current + "{}")
                current = ""
            }
            if !trimmed.isEmpty { previous = trimmed }
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty { pieces.append(current) }
        return pieces
    }

    /// Commands (with the space that ends them) and single characters.
    private static func tokens(of latex: String) -> [String] {
        var tokens: [String] = []
        var rest = Substring(latex)
        while let first = rest.first {
            var token = String(first)
            rest = rest.dropFirst()
            if first == "\\", let next = rest.first {
                if next.isLetter {
                    let name = rest.prefix { $0.isLetter }
                    token += name
                    rest = rest.dropFirst(name.count)
                    let spaces = rest.prefix { $0 == " " }
                    token += spaces
                    rest = rest.dropFirst(spaces.count)
                } else {
                    token.append(next)
                    rest = rest.dropFirst()
                }
            }
            tokens.append(token)
        }
        return tokens
    }
}
