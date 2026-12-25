import DesignKit
import SwiftUI

/// The editor on a sample note, for `-screen editor` and its variants:
/// `editor:caret` (caret in a styled line), `editor:select` (a selection),
/// `editor:card-made` (runs Make flashcard on a selection),
/// `editor:card-empty` (inserts an empty card), `editor:task` (toggles a task),
/// `editor:select-card` (a selection across a card), `editor:caret-bullet`
/// (caret just after a hidden bullet marker), `editor:fence` (a fence just typed),
/// `editor:empty` (an empty note, focused), `editor:slash` (the `/` menu on a
/// new line), `editor:slash-filter` (`/he` typed), `editor:slash-card` (`/card`
/// picked). `editor:math` and its variants show a note with math: `math-open` (an
/// inline formula opened), `math-typed` (one typed by hand, not closed yet),
/// `math-equation` (an equation opened), `math-broken` (one broken while typing),
/// `math-new` (an equation just inserted), `math-line` (a one-line equation opened),
/// `math-selected` (an equation selected). `editor:code` shows
/// code blocks in several languages. `editor:sticky` shows stickies, `sticky-caret` with the
/// caret in one, `sticky-new` one just inserted, `sticky-select` a selection across one.
/// `editor:links` shows links to items: `links-picker` (`[[` and a search typed), `links-recent`
/// (only `[[`), `links-new` (a title no item has), `links-slash` (`/link` typed), `links-words`
/// (the command on selected words), `links-made` (one just picked), `links-selected` (Backspace after one).
public struct NoteEditorPlayground: View {
    @State private var text: String
    private let script: EditorScript?

    public init(variant: String? = nil) {
        let sample =
            variant == "empty"
            ? ""
            : variant == "fence"
                ? Self.shortSample + "\n\n```java"
                : variant?.hasPrefix("math") == true
                    ? Self.mathSample
                    : ["card-made", "card-empty"].contains(variant)
                        ? Self.shortSample
                        : variant?.hasPrefix("slash") == true
                            ? Self.shortSample + "\n\n"
                            : variant == "code"
                                ? Self.codeSample
                                : variant?.hasPrefix("sticky") == true
                                    ? Self.stickySample
                                    : variant?.hasPrefix("links") == true ? Self.linkSample : Self.sample
        let source = sample as NSString
        _text = State(initialValue: sample)
        switch variant {
        case "caret":
            script = EditorScript(selection: Self.range(of: "**source of truth**", in: source, offset: 4))
        case "select":
            script = EditorScript(selection: Self.range(of: "a clean way to turn notes", in: source))
        case "card-made":
            script = EditorScript(
                selection: Self.range(of: "The notes are the source of truth", in: source), command: .makeFlashcard)
        case "card-empty":
            script = EditorScript(
                selection: Self.range(of: "Plain paragraph", in: source, offset: 0), command: .makeFlashcard)
        case "card-caret":
            script = EditorScript(selection: Self.range(of: "What does FTS5", in: source, offset: 4))
        case "task":
            script = EditorScript(
                selection: Self.range(of: "Write the layout fragment", in: source, offset: 3), command: nil)
        case "select-card":
            script = EditorScript(selection: Self.range(of: "FTS5 stand for?\n---\nFull-text search", in: source))
        case "caret-bullet":
            script = EditorScript(selection: Self.range(of: "Bullets keep", in: source, offset: 0))
        case "empty":
            script = EditorScript(selection: NSRange(location: 0, length: 0))
        case "fence":
            script = EditorScript(selection: NSRange(location: source.length, length: 0))
        case "slash":
            script = EditorScript(selection: NSRange(location: source.length, length: 0), typed: "/")
        case "slash-filter":
            script = EditorScript(selection: NSRange(location: source.length, length: 0), typed: "/he")
        case "slash-card":
            script = EditorScript(
                selection: NSRange(location: source.length, length: 0), typed: "/card", command: .pickRow)
        case "sticky-caret":
            script = EditorScript(selection: Self.range(of: "Stopped at", in: source, offset: 10))
        case "sticky-new":
            script = EditorScript(
                selection: NSRange(location: source.length, length: 0), typed: "/sticky", command: .pickRow)
        case "sticky-select":
            script = EditorScript(
                selection: Self.range(of: "the proof is the hard part\n```\n\nMulti-head", in: source))
        default:
            script = Self.mathScript(variant, in: source) ?? Self.linkScript(variant, in: source)
        }
    }

    private static func mathScript(_ variant: String?, in source: NSString) -> EditorScript? {
        let end = NSRange(location: source.length, length: 0)
        let equation = range(of: "$$\n\\int", in: source, offset: 0)
        return switch variant {
        case "math-open":
            EditorScript(
                selection: range(of: "$\\sigma", in: source, offset: 0), command: .openFormula,
                typedAfter: "+ \\frac{1}{n}")
        case "math-typed": EditorScript(selection: end, typed: " so $\\sqrt{x^2 + y^2")
        case "math-equation": EditorScript(selection: equation, command: .openFormula)
        case "math-broken": EditorScript(selection: equation, command: .openFormula, typedAfter: " + \\fra")
        case "math-new": EditorScript(selection: end, command: .equation)
        case "math-line":
            EditorScript(selection: range(of: "$$f(x)", in: source, offset: 0), command: .openFormula)
        case "math-selected": EditorScript(selection: equation)
        default: nil
        }
    }

    public var body: some View {
        NoteEditorView(
            text: $text, placeholder: "Write notes…", onUploadImage: nil, script: script, itemLinks: Self.sampleLinks
        )
        .background(Theme.background)
    }

    static func range(of needle: String, in source: NSString, offset: Int? = nil) -> NSRange {
        let found = source.range(of: needle)
        guard let offset else { return found }
        return NSRange(location: found.location + offset, length: 0)
    }

    static let mathSample = #"""
        # Attention

        Each head scores a query against every key, $e^{i\pi} + 1 = 0$ and $\sigma(z)_i = \frac{e^{z_i}}{\sum_j e^{z_j}}$, \#
        then mixes the values. A plan at $5 or $10 a month is not math, and **bold holds $\sqrt{2}$ too**.

        $$
        \int_{-\infty}^{\infty} e^{-x^2}\,dx = \sqrt{\pi}
        $$

        - The scale $\sqrt{d_k}$ keeps the variance near one
        - Broken LaTeX keeps its source: $\frac{a$

        ```card id=3f9a2c1e
        What does $\nabla \cdot \mathbf{E}$ equal?
        ---
        $$
        \nabla \cdot \mathbf{E} = \frac{\rho}{\varepsilon_0}
        $$
        ```

        $$f(x) = \begin{cases} 1 & x > 0 \\ 0 & \text{otherwise} \end{cases}$$

        The last paragraph
        """#

    static let stickySample = """
        # Attention

        ```sticky
        Skimmed it, worth a proper read
        ```

        The encoder maps the input to a sequence of representations.

        ```sticky
        Stopped at section 4, the proof is the hard part
        ```

        Multi-head attention lets the model look at different positions at once.

        ```sticky
        A longer one that says enough to need a second line in the column, which it wraps onto as any \
        paragraph would
        ```

        The last paragraph

        ```sticky
        Several lines, pasted in
        and the second of them
        ```

        """

    static let shortSample = """
        # Short note

        Plain paragraph with some words.

        The notes are the source of truth, so a card is just a fenced block.

        - one
        - two
        """

    static let codeSample = """
        # Code

        ```swift
        /// Opens the item, or a new note when there is none.
        @MainActor func open(_ id: String?) async throws -> Item {
            guard let id else { return try await library.create(title: "Untitled", count: 0x1F) }
            return items[id] ?? Item(id: id, starred: false) // a placeholder
        }
        ```

        ```python
        @dataclass
        class Card:
            front: str
            interval: float = 2.5  # days

            def due(self, now: int) -> bool:
                return self.interval * 86_400 < now and f"{self.front}" != ''
        ```

        ```rust
        fn longest<'a>(x: &'a str, y: &'a str) -> &'a str {
            /* nested /* comments */ work */
            if x.len() > y.len() { x } else { y }
        }
        ```

        ```sql
        SELECT id, title FROM items
        WHERE starred = true AND created_at > now() - interval '7 days' -- this week
        ORDER BY created_at DESC LIMIT 20;
        ```

        ```ts
        export const due = (cards: Card[], now = Date.now()): Card[] =>
          cards.filter((card) => card.dueAt <= now && `${card.id}`.length > 0);
        ```

        ```latex
        % Bayes' rule, the normalising sum written out
        \\begin{align*}
          P(A \\mid B) &= \\frac{P(B \\mid A)\\,P(A)}{\\sum_{i=1}^{n} P(B \\mid A_i)\\,P(A_i)} \\\\
          \\text{with } 0.5 &\\leq \\alpha
        \\end{align*}
        ```

        ```bash
        # Build and install the Mac app
        cd apple && scripts/release-mac.sh --clean "$HOME/Applications" || exit 1
        ```

        Plain paragraph at the end.
        """

    static let sample = """
        # Notes on the editor

        Markdown is the **source of truth**, and the editor styles it as you type: *italic*, `inline code`, \
        ~~strikethrough~~ and [links](https://developer.apple.com/documentation/uikit/textkit) all work. \
        Selecting text gives you a clean way to turn notes into flashcards.

        ## Lists and tasks

        - Bullets keep going when you press return
          - And nest with tab
        - Numbers too
        1. First step
        2. Second step

        - [x] Port the design tokens
        - [ ] Write the layout fragment
        - [ ] Make cards feel like cards

        > Quotes get a bar and quieter text, which suits a passage lifted from the source.

        ### Cards

        ```card id=3f9a2c1e
        What does FTS5 stand for?
        ---
        Full-text search, version 5: the SQLite extension.
        ```

        The notes are the source of truth, so a card is just a fenced block that any editor can read.

        ```card id=9b8c7d6e
        Why is a **card** a fenced block?
        ---
        Any markdown editor shows it as a readable code block, and the apps show it as a card.
        ```

        ---

        ```swift
        let editor = NoteEditorView(text: $notes)
        ```

        Plain paragraph at the end.
        """
}
