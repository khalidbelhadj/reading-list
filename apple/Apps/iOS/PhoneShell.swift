import DesignKit
import Features
import SwiftUI

/// The iPhone shell, modelled on the Claude app: the panel and the page are
/// one wide canvas, and opening the panel pans across it, both moving
/// together on one spring. The page is shaped like the screen (its corners
/// follow the display's), so sliding it looks like the screen itself moving
/// aside. An edge swipe opens the panel, tracking the finger one to one; a
/// swipe left or a tap on the visible strip of the page closes it. Search
/// widens the panel to the whole screen, its field riding the keyboard.
struct PhoneShell: View {
    @Bindable var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The finger's travel while dragging the page; zero at rest.
    @State private var dragX: CGFloat = 0

    private static let peek: CGFloat = 64
    /// The corner radius of current iPhone screens, so the page reads as the screen itself.
    private static let screenCornerRadius: CGFloat = 55

    private var spring: Animation {
        #if DEBUG
            if model.route.name == "panel", model.route.argument == "autoplay" {
                return .spring(duration: 2.4, bounce: 0)
            }
        #endif
        return reduceMotion ? .easeInOut(duration: 0.2) : .snappy(duration: 0.3)
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            // Searching, the panel takes the whole screen and the page goes off the edge.
            let panelWidth = model.isSearchActive ? width : width - Self.peek
            let progress = min(max(((model.isPanelOpen ? panelWidth : 0) + dragX) / panelWidth, 0), 1)
            let shift = (reduceMotion ? (progress > 0.5 ? 1 : 0) : progress) * panelWidth
            ZStack(alignment: .leading) {
                PanelView(model: model)
                    .padding(.top, Self.windowInsets.top)
                    // A safe area, not padding: with the keyboard up it gives way, leaving no gap.
                    .safeAreaPadding(.bottom, Self.windowInsets.bottom)
                    .frame(width: panelWidth)
                    .frame(maxHeight: .infinity)
                    // One canvas: the panel moves exactly as far as the page.
                    .offset(x: reduceMotion ? 0 : shift - panelWidth)
                    .opacity(reduceMotion ? progress : 1)
                    // Behind the page: flattened, so its glass can't draw over the page's edge.
                    .compositingGroup()
                    .zIndex(0)
                main(progress: progress)
                    .padding(.top, Self.windowInsets.top)
                    // A safe area, not padding: scrolling content runs to the bottom edge.
                    .safeAreaPadding(.bottom, Self.windowInsets.bottom)
                    .frame(width: width)
                    .frame(maxHeight: .infinity)
                    .background(Theme.background)
                    .overlay(alignment: .top) { topButtons.padding(.top, Self.windowInsets.top + 4) }
                    // The page keeps the screen's shape, so it reads as the screen sliding aside.
                    // Raised as the panel opens: a touch lighter than the panel, with a soft shadow on it.
                    .overlay { Theme.fg(0.05).opacity(progress).allowsHitTesting(false) }
                    // Only while the panel shows: with the keyboard up the page ends above it, square.
                    .clipShape(
                        RoundedRectangle(cornerRadius: progress > 0 ? Self.screenCornerRadius : 0, style: .continuous)
                    )
                    .shadow(color: .black.opacity(0.25 * progress), radius: 20, x: -3)
                    .overlay { if model.isPanelOpen { closeLayer(panelWidth: panelWidth) } }
                    .offset(x: shift)
                    .zIndex(1)
            }
            .animation(spring, value: model.isPanelOpen)
            .animation(spring, value: model.isSearchActive)
            // The screen edge opens the panel: the system's recognizer, which wins over scrolling
            // and cancels the touch on the content, so the editor does not take focus.
            .gesture(
                PagePan(edge: true) {
                    // A review's notes are a step into the review: there the edge goes back to its card.
                    if !model.isInReviewNotes { dragX = max(0, $0) }
                } ended: { travel, velocity in
                    if model.isInReviewNotes {
                        if travel + velocity * 0.15 > panelWidth / 3 { model.goBack() }
                        return
                    }
                    settle(open: model.isPanelOpen || travel + velocity * 0.15 > panelWidth / 2)
                })
        }
        .ignoresSafeArea(.container)
        .background(Theme.background)
        // Behind the keyboard and its bar is the window, black by default: give it the page's colour.
        .background(WindowBackground())
        .onChange(of: model.isPanelOpen) { _, open in
            if !open {
                dismissKeyboard()
                model.endSearch()
            }
        }
        // Close search clears the model; the field would otherwise keep the keyboard up.
        .onChange(of: model.isSearchActive) { _, active in
            if !active { dismissKeyboard() }
        }
    }

    private func main(progress: CGFloat) -> some View {
        DetailView(model: model)
    }

    @ViewBuilder private var topButtons: some View {
        if model.destination != .review {
            HStack {
                GlassIconButton(.layoutSidebar, label: "Open the list") { model.isPanelOpen = true }
                if model.showsLinkBack {
                    GlassIconButton(.chevronLeft, label: "Back") { model.goBack() }
                        .transition(.opacity)
                }
                Spacer()
                // A new identity once the panel starts to open: the menu's button leaves, and the open
                // menu goes with it rather than hanging over the panel.
                ItemMenu(model: model).id(model.isPanelOpen || dragX != 0)
            }
            .padding(.horizontal, 16)
        }
    }

    /// While the panel is open the page is inert: a tap or a drag left brings it back.
    private func closeLayer(panelWidth: CGFloat) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture { settle(open: false) }
            .gesture(
                PagePan(edge: false) {
                    dragX = min(0, $0)
                } ended: { travel, velocity in
                    settle(open: travel + velocity * 0.15 > -panelWidth / 2)
                })
    }

    /// Ends a drag (or a tap): the page springs to open or closed from where the finger left it.
    private func settle(open: Bool) {
        withAnimation(spring) {
            model.isPanelOpen = open
            dragX = 0
        }
    }

    /// The window's safe area, read directly: inside a container that ignores
    /// the safe area a GeometryReader reports none.
    private static var windowInsets: UIEdgeInsets { window?.safeAreaInsets ?? .zero }

    private static var window: UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// A pan that reports the finger's horizontal travel as it moves and its
/// travel and speed when it lifts (or the system cancels it, so the page
/// always settles). `edge`: only from the screen's left edge.
private struct PagePan: UIGestureRecognizerRepresentable {
    let edge: Bool
    let changed: (CGFloat) -> Void
    let ended: (_ travel: CGFloat, _ velocity: CGFloat) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        guard edge else { return UIPanGestureRecognizer() }
        let recognizer = UIScreenEdgePanGestureRecognizer()
        recognizer.edges = .left
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> EdgeFirst { EdgeFirst() }

    /// A touch at the screen edge goes to the swipe first: the content's own
    /// taps wait for it to fail, so a swipe never also focuses the editor.
    final class EdgeFirst: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool { true }
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let travel = recognizer.translation(in: recognizer.view).x
        switch recognizer.state {
        case .began:
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            changed(travel)
        case .changed:
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { changed(travel) }
        case .ended, .cancelled, .failed:
            ended(travel, recognizer.velocity(in: recognizer.view).x)
            // In case the content took focus as the touch began.
            DispatchQueue.main.async {
                UIApplication.shared.sendAction(
                    #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        default:
            break
        }
    }
}

/// Paints the window and the root view behind SwiftUI in the page's colour.
/// The keyboard's bar floats over whatever is there, and both are black by
/// default, which showed as a black band above the keyboard. Set once the
/// view is actually in its window.
private struct WindowBackground: UIViewRepresentable {
    func makeUIView(context: Context) -> Probe { Probe() }
    func updateUIView(_ view: Probe, context: Context) {}

    final class Probe: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window else { return }
            let color = UIColor(Theme.background)
            window.backgroundColor = color
            window.rootViewController?.view.backgroundColor = color
        }
    }
}
