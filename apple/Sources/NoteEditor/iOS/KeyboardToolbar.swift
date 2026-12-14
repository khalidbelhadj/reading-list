#if os(iOS)
    import UIKit

    /// Above the keyboard, as in Notes: one glass capsule with bold,
    /// italic, list, task and card, and a round glass button at the right
    /// that puts the keyboard away. Clear around them, so the page shows
    /// through instead of a black band.
    final class KeyboardToolbar: UIView {
        private let height: CGFloat = 44

        init(engine: EditorEngine, dismiss: @escaping () -> Void) {
            super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 60))
            autoresizingMask = .flexibleWidth
            backgroundColor = .clear
            let actions: [(String, String, () -> Void)] = [
                ("bold", "Bold", { engine.toggleInline("**") }),
                ("italic", "Italic", { engine.toggleInline("*") }),
                ("list.bullet", "Bullet list", { engine.toggleList(.bullet) }),
                ("checklist", "Task list", { engine.toggleList(.task) }),
                ("rectangle.on.rectangle", "Make flashcard", { engine.makeFlashcard() }),
            ]
            let tools = UIStackView(arrangedSubviews: actions.map { plainButton($0.0, $0.1, $0.2) })
            tools.axis = .horizontal
            tools.spacing = 2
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

        private func plainButton(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> UIButton {
            var configuration = UIButton.Configuration.plain()
            configuration.image = UIImage(systemName: symbol)
            configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(
                pointSize: 17, weight: .medium)
            configuration.baseForegroundColor = .label
            let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
            button.accessibilityLabel = label
            button.widthAnchor.constraint(equalToConstant: height).isActive = true
            return button
        }
    }
#endif
