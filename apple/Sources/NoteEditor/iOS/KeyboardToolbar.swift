#if os(iOS)
    import UIKit

    /// Above the keyboard, as in Notes: one glass capsule with bold,
    /// italic, code, lists, link to item, formula and card, and a round glass button at the right
    /// that puts the keyboard away. Clear around them, so the page shows
    /// through instead of a black band. While a formula is open the capsule
    /// holds the LaTeX keys the iPhone keyboard hides two layers down.
    final class KeyboardToolbar: UIView {
        private let height: CGFloat = 44
        /// Seven tools and the round button fit the narrowest iPhone.
        private static let toolWidth: CGFloat = 40
        private var writingTools = UIStackView()
        private var mathTools = UIStackView()

        var showsMathKeys = false {
            didSet {
                writingTools.isHidden = showsMathKeys
                mathTools.isHidden = !showsMathKeys
            }
        }

        init(engine: EditorEngine, dismiss: @escaping () -> Void) {
            super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 60))
            autoresizingMask = .flexibleWidth
            backgroundColor = .clear
            let actions: [(String, String, () -> Void)] = [
                ("bold", "Bold", { engine.toggleInline("**") }),
                ("italic", "Italic", { engine.toggleInline("*") }),
                ("link", "Link to item", { engine.linkToItem() }),
                ("function", "Formula", { engine.toggleFormula() }),
                ("rectangle.on.rectangle", "Make flashcard", { engine.makeFlashcard() }),
            ]
            writingTools = UIStackView(
                arrangedSubviews: actions.map { plainButton($0.0, $0.1, width: Self.toolWidth, $0.2) })
            writingTools.insertArrangedSubview(codeButton(engine), at: 2)
            writingTools.insertArrangedSubview(listButton(engine), at: 3)
            let keys: [(String, String, String, Int)] = [
                ("\\", "Backslash", "\\", 0), ("^", "Superscript", "^{}", 1), ("_", "Subscript", "_{}", 1),
                ("a/b", "Fraction", "\\frac{}{}", 3), ("√", "Square root", "\\sqrt{}", 1),
            ]
            mathTools = UIStackView(
                arrangedSubviews: keys.map { title, label, latex, back in
                    keyButton(title, label) { engine.typeMath(latex, caretBack: back) }
                })
            mathTools.addArrangedSubview(
                plainButton("arrow.right.to.line", "Next part") { _ = engine.moveToNextSlot() })
            mathTools.addArrangedSubview(plainButton("checkmark", "Done with formula") { engine.finishFormula() })
            mathTools.isHidden = true
            let tools = UIStackView(arrangedSubviews: [writingTools, mathTools])
            for stack in [writingTools, mathTools] {
                stack.axis = .horizontal
                stack.spacing = 0
            }
            let capsule = glass(around: tools, inset: 6)
            let done = glass(around: plainButton("keyboard.chevron.compact.down", "Hide keyboard", dismiss), inset: 0)
            for view in [capsule, done] {
                view.translatesAutoresizingMaskIntoConstraints = false
                addSubview(view)
            }
            NSLayoutConstraint.activate([
                capsule.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
                capsule.centerYAnchor.constraint(equalTo: centerYAnchor),
                capsule.heightAnchor.constraint(equalToConstant: height),
                done.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
                done.centerYAnchor.constraint(equalTo: centerYAnchor),
                done.widthAnchor.constraint(equalToConstant: height),
                done.heightAnchor.constraint(equalToConstant: height),
            ])
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        /// Only the glass takes touches; taps beside it reach nothing.
        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            subviews.contains { $0.frame.contains(point) }
        }

        private func glass(around content: UIView, inset: CGFloat) -> UIVisualEffectView {
            let effect = UIGlassEffect()
            effect.isInteractive = true
            let view = UIVisualEffectView(effect: effect)
            view.cornerConfiguration = .capsule()
            content.translatesAutoresizingMaskIntoConstraints = false
            view.contentView.addSubview(content)
            NSLayoutConstraint.activate([
                content.leadingAnchor.constraint(equalTo: view.contentView.leadingAnchor, constant: inset),
                content.trailingAnchor.constraint(equalTo: view.contentView.trailingAnchor, constant: -inset),
                content.topAnchor.constraint(equalTo: view.contentView.topAnchor),
                content.bottomAnchor.constraint(equalTo: view.contentView.bottomAnchor),
            ])
            return view
        }

        private func keyButton(_ title: String, _ label: String, _ action: @escaping () -> Void) -> UIButton {
            var configuration = UIButton.Configuration.plain()
            var text = AttributedString(title)
            text.font = EditorFonts.font(FontSpec(size: 17, weight: 500, mono: true))
            configuration.attributedTitle = text
            configuration.contentInsets = .zero
            configuration.baseForegroundColor = .label
            let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
            button.accessibilityLabel = label
            button.widthAnchor.constraint(equalToConstant: 40).isActive = true
            return button
        }

        /// Both kinds of code behind one button: a menu, since the toolbar has no room for two.
        private func codeButton(_ engine: EditorEngine) -> UIButton {
            let button = plainButton("chevron.left.forwardslash.chevron.right", "Code", width: Self.toolWidth) {}
            button.menu = UIMenu(children: [
                UIAction(title: "Inline code", image: UIImage(systemName: "chevron.left.forwardslash.chevron.right")) {
                    _ in engine.toggleInline("`")
                },
                UIAction(title: "Code block", image: UIImage(systemName: "curlybraces")) { _ in
                    engine.insertCodeBlock()
                },
            ])
            button.showsMenuAsPrimaryAction = true
            return button
        }

        private func listButton(_ engine: EditorEngine) -> UIButton {
            let button = plainButton("list.bullet", "Lists", width: Self.toolWidth) {}
            button.menu = UIMenu(children: [
                UIAction(title: "Bulleted list", image: UIImage(systemName: "list.bullet")) { _ in
                    engine.toggleList(.bullet)
                },
                UIAction(title: "Task list", image: UIImage(systemName: "checklist")) { _ in
                    engine.toggleList(.task)
                },
            ])
            button.showsMenuAsPrimaryAction = true
            return button
        }

        private func plainButton(
            _ symbol: String, _ label: String, width: CGFloat = 44, _ action: @escaping () -> Void
        ) -> UIButton {
            var configuration = UIButton.Configuration.plain()
            configuration.image = UIImage(systemName: symbol)
            configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(
                pointSize: 17, weight: .medium)
            configuration.baseForegroundColor = .label
            configuration.contentInsets = .zero
            let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
            button.accessibilityLabel = label
            button.widthAnchor.constraint(equalToConstant: width).isActive = true
            return button
        }
    }
#endif
