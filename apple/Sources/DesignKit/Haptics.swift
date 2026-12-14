import SwiftUI

#if os(iOS)
    import UIKit
#endif

/// Physical feedback on iPhone, kept rare so each one means something: this
/// is the whole vocabulary (see docs/interaction.md, "Feel"). A no-op on the
/// Mac. The generators are prepared ahead and re-prepared after each use, so
/// a haptic fires without latency; call `prepare()` when a gesture-heavy
/// screen (review) appears.
@MainActor
public enum Haptics {
    #if os(iOS)
        private static let soft = UIImpactFeedbackGenerator(style: .soft)
        private static let light = UIImpactFeedbackGenerator(style: .light)
        private static let medium = UIImpactFeedbackGenerator(style: .medium)
        private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
        private static let selection = UISelectionFeedbackGenerator()
        private static let notification = UINotificationFeedbackGenerator()
    #endif

    /// Warms every generator.
    public static func prepare() {
        #if os(iOS)
            soft.prepare()
            light.prepare()
            medium.prepare()
            rigid.prepare()
            selection.prepare()
            notification.prepare()
        #endif
    }

    /// A card flips to its back: a soft impact.
    public static func flip() {
        #if os(iOS)
            soft.impactOccurred()
            soft.prepare()
        #endif
    }

    /// A swipe crosses a rating threshold: one selection tick per crossing.
    public static func thresholdTick() {
        #if os(iOS)
            selection.selectionChanged()
            selection.prepare()
        #endif
    }

    /// A card is rated: Again is rigid; Hard, Good and Easy are light, Easy a
    /// little stronger.
    public static func rated(_ rating: Rating) {
        #if os(iOS)
            switch rating {
            case .again:
                rigid.impactOccurred()
                rigid.prepare()
            case .hard, .good:
                light.impactOccurred()
                light.prepare()
            case .easy:
                light.impactOccurred(intensity: 1)
                light.prepare()
            }
        #endif
    }

    /// The review is finished: a success notification.
    public static func finished() { succeed() }

    /// A card is made in the notes: a medium impact.
    public static func cardMade() {
        #if os(iOS)
            medium.impactOccurred()
            medium.prepare()
        #endif
    }

    /// An item is created from the New menu: a light impact.
    public static func created() {
        #if os(iOS)
            light.impactOccurred()
            light.prepare()
        #endif
    }

    /// An item is saved from the New sheet: a success notification.
    public static func saved() { succeed() }

    /// Star or mark read (swipe or menu): a light impact.
    public static func toggled() {
        #if os(iOS)
            light.impactOccurred(intensity: 0.7)
            light.prepare()
        #endif
    }

    /// A full swipe that deletes: a warning notification.
    public static func destructive() {
        #if os(iOS)
            notification.notificationOccurred(.warning)
            notification.prepare()
        #endif
    }

    private static func succeed() {
        #if os(iOS)
            notification.notificationOccurred(.success)
            notification.prepare()
        #endif
    }
}
