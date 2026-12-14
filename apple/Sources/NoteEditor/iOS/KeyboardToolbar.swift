#if os(iOS)
    import UIKit

    /// Round glass buttons above the keyboard: bold, italic, list, task,
    /// card, and one to put the keyboard away.
    final class KeyboardToolbar: UIView {
        private let buttonSize: CGFloat = 44

        init(engine: EditorEngine, dismiss: @escaping () -> Void) {
            super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 60))
            autoresizingMask = .flexibleWidth
            let stack = UIStackView()
            stack.axis = .horizontal
            stack.spacing = 10
            stack.alignment = .center
            stack.translatesAutoresizingMaskIntoConstraints = false
            let actions: [(String, () -> Void)] = [
                ("bold", { engine.toggleInline("**") }),
                ("italic", { engine.toggleInline("*") }),
                ("list.bullet", { engine.toggleList(.bullet) }),
                ("checklist", { engine.toggleList(.task) }),
                ("rectangle.on.rectangle", { engine.makeFlashcard() }),
            ]
            for (symbol, action) in actions { stack.addArrangedSubview(button(symbol, action)) }
            stack.addArrangedSubview(UIView())
            stack.addArrangedSubview(button("keyboard.chevron.compact.down", dismiss))
            addSubview(stack)
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
                stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
                stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        private func button(_ symbol: String, _ action: @escaping () -> Void) -> UIButton {
            var configuration = UIButton.Configuration.glass()
            configuration.image = UIImage(systemName: symbol)
            configuration.cornerStyle = .capsule
            configuration.baseForegroundColor = .label
            let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
            button.widthAnchor.constraint(equalToConstant: buttonSize).isActive = true
            button.heightAnchor.constraint(equalToConstant: buttonSize).isActive = true
            return button
        }
    }
#endif
