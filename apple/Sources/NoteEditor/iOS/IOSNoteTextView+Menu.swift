#if os(iOS)
    import UIKit

    extension NoteTextView {
        /// The edit menu's additions: card actions first, then Format.
        func editorMenuElements() -> [UIMenuElement] {
            var elements: [UIMenuElement] = []
            if engine.isInCard {
                elements.append(
                    UIAction(title: "Unwrap card", image: UIImage(systemName: "rectangle.dashed")) { [engine] _ in
                        engine?.unwrapCard()
                    })
                elements.append(
                    UIAction(title: "Delete card", image: UIImage(systemName: "trash"), attributes: .destructive) {
                        [engine] _ in engine?.deleteCard()
                    })
            } else if engine.canMakeCard {
                elements.append(
                    UIAction(title: "Make flashcard", image: UIImage(systemName: "rectangle.on.rectangle")) {
                        [engine] _ in engine?.makeFlashcard()
                    })
            }
            if engine.canLinkToItem {
                elements.append(
                    UIAction(title: "Link to item", image: UIImage(systemName: "link")) { [engine] _ in
                        engine?.linkToItem()
                    })
            }
            let format = UIMenu(
                title: "Format", image: UIImage(systemName: "textformat"),
                children: [
                    UIAction(title: "Bold", image: UIImage(systemName: "bold")) { [engine] _ in
                        engine?.toggleInline("**")
                    },
                    UIAction(title: "Italic", image: UIImage(systemName: "italic")) { [engine] _ in
                        engine?.toggleInline("*")
                    },
                    UIAction(
                        title: "Inline code", image: UIImage(systemName: "chevron.left.forwardslash.chevron.right")
                    ) {
                        [engine] _ in engine?.toggleInline("`")
                    },
                    UIAction(title: "Code block", image: UIImage(systemName: "curlybraces")) { [engine] _ in
                        engine?.insertCodeBlock()
                    },
                    UIAction(title: "Web link", image: UIImage(systemName: "globe")) { [engine] _ in
                        engine?.insertLink()
                    },
                    UIAction(title: "Formula", image: UIImage(systemName: "function")) { [engine] _ in
                        engine?.toggleFormula()
                    },
                    UIAction(title: "Equation", image: UIImage(systemName: "sum")) { [engine] _ in
                        engine?.insertEquation()
                    },
                    UIAction(title: "Bulleted list", image: UIImage(systemName: "list.bullet")) { [engine] _ in
                        engine?.toggleList(.bullet)
                    },
                    UIAction(title: "Task list", image: UIImage(systemName: "checklist")) { [engine] _ in
                        engine?.toggleList(.task)
                    },
                ])
            elements.append(format)
            return elements
        }

        func openItem(_ id: String) {
            resignFirstResponder()
            engine.itemLinks?.open(id)
        }
    }
#endif
