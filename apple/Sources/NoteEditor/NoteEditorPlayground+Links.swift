import DesignKit
import SwiftUI

/// The playground's links to items: a sample note and a few items to link to.
extension NoteEditorPlayground {
    static func linkScript(_ variant: String?, in source: NSString) -> EditorScript? {
        let end = NSRange(location: source.length, length: 0)
        return switch variant {
        case "links-picker": EditorScript(selection: end, typed: "[[ba")
        case "links-recent": EditorScript(selection: end, typed: "[[")
        case "links-new": EditorScript(selection: end, typed: "[[Error analysis")
        case "links-slash": EditorScript(selection: end, typed: "/link")
        case "links-words":
            EditorScript(selection: range(of: "updating a belief", in: source), command: .linkToItem)
        case "links-made":
            EditorScript(selection: end, typed: "[[bayes", command: .pickRow, typedAfter: " is next")
        case "links-selected":
            EditorScript(selection: range(of: ", then", in: source, offset: 0), command: .selectBefore)
        default: nil
        }
    }

    private static let items: [(id: String, title: String, target: ItemLinkTarget)] = [
        (
            "bayes", "Bayes theorem, the geometry of changing beliefs", "https://www.youtube.com/watch?v=HZGCoVF3YvM",
            nil
        ),
        ("bandits", "Multi-armed bandits", "https://en.wikipedia.org/wiki/Multi-armed_bandit", nil),
        ("backprop", "Backpropagation", "", nil),
        ("probability", "Probability", "", Theme.listColor("blue")),
    ].map { id, title, url, dot in
        (id, title, ItemLinkTarget(title: title, faviconURLs: dot == nil ? faviconURLs(url: url) : [], dot: dot))
    }

    static let sampleLinks = NoteItemLinks(
        find: { query in
            items.filter { query.isEmpty || $0.title.lowercased().contains(query.lowercased()) }.map {
                PaletteRow(
                    id: $0.id, title: $0.title, icon: .fileFilled, faviconURLs: $0.target.faviconURLs,
                    dot: $0.target.dot)
            }
        },
        create: { _ in "backprop" },
        target: { id in items.first { $0.id == id }?.target },
        open: { _ in })

    static let linkSample = """
        # Beliefs

        Start with [Bayes theorem](readinglist://item/bayes), then come back here. It is about updating a belief \
        when evidence arrives, which is what [Multi-armed bandits](readinglist://item/bandits) do one pull at a time.

        ## After [Backpropagation](readinglist://item/backprop)

        - [Probability](readinglist://item/probability) has the rest of the reading
        - [Bayes theorem, the geometry of changing beliefs, with every worked example](readinglist://item/bayes) twice
        - [ ] Read [Multi-armed bandits](readinglist://item/bandits)
        - [An item that was deleted](readinglist://item/gone)

        > As [Probability](readinglist://item/probability) says, and a [web link](https://example.com) for comparison

        ```card id=1a2b3c
        What does [Bayes theorem](readinglist://item/bayes) relate?
        ---
        A conditional probability and its reverse.
        ```


        """
}
