import DesignKit
import Features
import SwiftUI

/// The iPhone shell, modelled on the Claude app: the panel is a page that
/// already lives to the left of the item view, and opening it pans across
/// one wide canvas. The item view keeps its size and slides right by the
/// panel's width; the panel moves with it, starting a little to the left and
/// settling. An edge swipe opens it, tracking the finger one to one; a swipe
/// left or a tap on the visible strip of the item view closes it.
struct PhoneShell: View {
    @Bindable var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var dragX: CGFloat = 0

    private static let peek: CGFloat = 64
    /// How far left of its resting place the closed panel waits, as a share of its width.
    private static let parallax: CGFloat = 0.3

    private var spring: Animation {
        #if DEBUG
            if model.route.name == "panel", model.route.argument == "autoplay" {
                return .spring(duration: 2.4, bounce: 0)
            }
        #endif
        return reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.38, bounce: 0)
    }

    var body: some View {
        GeometryReader { geometry in
            let panelWidth = geometry.size.width - Self.peek
            let progress = min(max(((model.isPanelOpen ? panelWidth : 0) + dragX) / panelWidth, 0), 1)
            ZStack(alignment: .leading) {
                PanelView(model: model)
                    .padding(.top, Self.windowInsets.top)
                    .padding(.bottom, Self.windowInsets.bottom)
                    .frame(width: panelWidth)
                    .frame(maxHeight: .infinity)
                    .offset(x: reduceMotion ? 0 : -Self.parallax * panelWidth * (1 - progress))
                    .opacity(reduceMotion ? progress : 1)
                main(progress: progress)
                    .padding(.top, Self.windowInsets.top)
                    // A safe area, not padding: scrolling content runs to the bottom edge.
                    .safeAreaPadding(.bottom, Self.windowInsets.bottom)
                    .frame(width: geometry.size.width)
                    .frame(maxHeight: .infinity)
                    .background(pageColor)
                    // The seam is a single hairline, no shadow.
                    .overlay(alignment: .leading) {
                        Theme.fg(0.08).frame(width: 1).opacity(progress)
                    }
                    .overlay { if progress > 0.01 { closeLayer(progress: progress, panelWidth: panelWidth) } }
                    // Reduce Motion: the panel fades in beneath instead of the page sliding.
                    .offset(x: (reduceMotion ? (progress > 0.5 ? 1 : 0) : progress) * panelWidth)
                if !model.isPanelOpen { edgeStrip(panelWidth: panelWidth) }
            }
            .animation(spring, value: model.isPanelOpen)
            .animation(spring, value: dragX == 0)
        }
        .ignoresSafeArea(.container)
        .background(pageColor)
        .onChange(of: model.isPanelOpen) { _, open in if !open { dismissKeyboard() } }
    }

    /// The review sits on the card colour so its white cards stand off the page.
    private var pageColor: Color { model.destination == .review ? Theme.reviewPage : Theme.background }

    private func main(progress: CGFloat) -> some View {
        ZStack(alignment: .top) {
            DetailView(model: model)
            if model.destination != .review {
                HStack {
                    GlassIconButton(.layoutSidebar, label: "Open the list") { model.isPanelOpen = true }
                    Spacer()
                    ItemMenu(model: model)
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
            }
        }
    }

    /// While the panel is open the item view is unchanged but inert: a tap
    /// or a swipe left brings it back.
    private func closeLayer(progress: CGFloat, panelWidth: CGFloat) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture { model.isPanelOpen = false }
            .gesture(
                DragGesture(minimumDistance: 8)
                    .updating($dragX) { value, state, _ in state = min(0, value.translation.width) }
                    .onEnded { value in
                        if value.predictedEndTranslation.width < -panelWidth / 2 {
                            model.isPanelOpen = false
                        }
                    })
    }

    private func edgeStrip(panelWidth: CGFloat) -> some View {
        Color.clear
            .frame(width: 24)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 6)
                    .updating($dragX) { value, state, _ in state = max(0, value.translation.width) }
                    .onEnded { value in
                        if value.predictedEndTranslation.width > panelWidth / 2 {
                            model.isPanelOpen = true
                        }
                    })
    }

    /// The window's safe area, read directly: inside a container that ignores
    /// the safe area a GeometryReader reports none.
    private static var windowInsets: UIEdgeInsets {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.safeAreaInsets
            ?? .zero
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
