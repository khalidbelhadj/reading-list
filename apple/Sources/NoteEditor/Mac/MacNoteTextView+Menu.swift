#if os(macOS)
    import AppKit

    /// Formatting and card actions, reachable from the right-click menu, the
    /// app's menu bar (through the responder chain) and the shortcuts.
    extension NoteTextView {
        @objc func toggleBold(_ sender: Any?) { engine.toggleInline("**") }
        @objc func toggleItalic(_ sender: Any?) { engine.toggleInline("*") }
        @objc func toggleInlineCode(_ sender: Any?) { engine.toggleInline("`") }
        @objc func toggleStrikethrough(_ sender: Any?) { engine.toggleInline("~~") }
        @objc func insertMarkdownLink(_ sender: Any?) { engine.insertLink() }
        @objc func linkToItem(_ sender: Any?) { engine.linkToItem() }
        @objc func toggleFormula(_ sender: Any?) { engine.toggleFormula() }
        @objc func insertEquation(_ sender: Any?) { engine.insertEquation() }
        @objc func toggleBulletList(_ sender: Any?) { engine.toggleList(.bullet) }
        @objc func toggleTaskList(_ sender: Any?) { engine.toggleList(.task) }
        @objc func makeFlashcard(_ sender: Any?) { engine.makeFlashcard() }
        @objc func deleteFlashcard(_ sender: Any?) { engine.deleteCard() }
        @objc func unwrapFlashcard(_ sender: Any?) { engine.unwrapCard() }

        override func validateMenuItem(_ item: NSMenuItem) -> Bool {
            switch item.action {
            case #selector(makeFlashcard(_:)): engine.canMakeCard
            case #selector(deleteFlashcard(_:)), #selector(unwrapFlashcard(_:)): engine.isInCard
            case #selector(linkToItem(_:)): engine.canLinkToItem
            default: super.validateMenuItem(item)
            }
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            guard let menu = super.menu(for: event) else { return nil }
            var items: [NSMenuItem] = []
            if let open = openItemMenuItem(for: event) { items += [open, .separator()] }
            if engine.isInCard {
                items.append(menuItem("Unwrap card", #selector(unwrapFlashcard(_:))))
                items.append(menuItem("Delete card", #selector(deleteFlashcard(_:))))
            } else {
                let flashcard = menuItem("Make flashcard", #selector(makeFlashcard(_:)), key: "k")
                flashcard.keyEquivalentModifierMask = [.command, .shift]
                items.append(flashcard)
            }
            let format = NSMenuItem(title: "Format", action: nil, keyEquivalent: "")
            format.submenu = formatMenu()
            items.append(format)
            items.append(.separator())
            for (offset, item) in items.enumerated() { menu.insertItem(item, at: offset) }
            return menu
        }

        private func menuItem(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = self
            return item
        }

        private func formatMenu() -> NSMenu {
            let menu = NSMenu(title: "Format")
            let bold = menuItem("Bold", #selector(toggleBold(_:)), key: "b")
            let italic = menuItem("Italic", #selector(toggleItalic(_:)), key: "i")
            let code = menuItem("Code", #selector(toggleInlineCode(_:)), key: "e")
            let link = menuItem("Web link", #selector(insertMarkdownLink(_:)), key: "k")
            let formula = menuItem("Formula", #selector(toggleFormula(_:)), key: "e")
            formula.keyEquivalentModifierMask = [.command, .shift]
            for item in [bold, italic, code] { item.keyEquivalentModifierMask = [.command] }
            // ⌘K belongs to the command palette.
            link.keyEquivalentModifierMask = [.command, .option]
            menu.items = [
                bold, italic, code, menuItem("Strikethrough", #selector(toggleStrikethrough(_:))),
                .separator(), menuItem("Link to item", #selector(linkToItem(_:))), link,
                .separator(), formula, menuItem("Equation", #selector(insertEquation(_:))),
                .separator(), menuItem("Bulleted list", #selector(toggleBulletList(_:))),
                menuItem("Task list", #selector(toggleTaskList(_:))),
            ]
            return menu
        }
    }
#endif
