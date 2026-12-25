import Foundation

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// What the engine needs from a platform text view.
@MainActor
protocol EditorHost: AnyObject {
    var storage: NSTextStorage { get }
    var selection: NSRange { get set }
    /// Replaces text as one undoable step, with the change delegates the
    /// engine listens to.
    func replaceText(_ range: NSRange, with text: String)
    var hasFocus: Bool { get }
    /// An input method is holding text it has not committed.
    var isComposing: Bool { get }
    /// Commits it as it stands.
    func endComposing()
    func resetText(_ text: String)
    /// Redraws layout fragments after attribute-only changes, which the text
    /// system does not always treat as a reason to rebuild them.
    func invalidateLayout(_ range: NSRange)
    func setTypingAttributes(_ attributes: [NSAttributedString.Key: Any])
}
