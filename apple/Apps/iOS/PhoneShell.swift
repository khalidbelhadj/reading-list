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
    @GestureState private var dragX: CGFloat = 0

    private static let peek: CGFloat = 64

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
                    .padding(.bottom, Self.windowInsets.bottom)
                    .frame(width: panelWidth)
                    .frame(maxHeight: .infinity)
                    // One canvas: the panel moves exactly as far as the page.
                    .offset(x: reduceMotion ? 0 : shift - panelWidth)
                    .opacity(reduceMotion ? progress : 1)
                main(progress: progress)
                    .padding(.top, Self.windowInsets.top)
                    // A safe area, not padding: scrolling content runs to the bottom edge.
                    .safeAreaPadding(.bottom, Self.windowInsets.bottom)
                    .frame(width: width)
                    .frame(maxHeight: .infinity)
                    .background(pageColor)
                    .overlay { edgeGlass }
                    .overlay(alignment: .top) { topButtons.padding(.top, Self.windowInsets.top + 4) }
                    // The page keeps the screen's shape, so it reads as the screen sliding aside.
                    .clipShape(ConcentricRectangle())
                    .overlay {
                        ConcentricRectangle().stroke(Theme.fg(0.1), lineWidth: 1).opacity(progress)
                            .allowsHitTesting(false)
                    }
                    .overlay { if progress > 0.01 { closeLayer(progress: progress, panelWidth: panelWidth) } }
                    .offset(x: shift)
                if !model.isPanelOpen { edgeStrip(panelWidth: panelWidth) }
            }
            .animation(spring, value: model.isPanelOpen)
            .animation(spring, value: model.isSearchActive)
            .animation(spring, value: dragX == 0)
        }
        .ignoresSafeArea(.container)
        .background(Theme.background)
        .onChange(of: model.isPanelOpen) { _, open in
            if !open {
                dismissKeyboard()
                model.endSearch()
            }
        }
    }

    /// The review sits on the card colour so its white cards stand off the page.
    private var pageColor: Color { model.destination == .review ? Theme.reviewPage : Theme.background }

    private func main(progress: CGFloat) -> some View {
        DetailView(model: model)
    }

    @ViewBuilder private var topButtons: some View {
        if model.destination != .review {
            HStack {
                GlassIconButton(.layoutSidebar, label: "Open the list") { model.isPanelOpen = true }
                Spacer()
                ItemMenu(model: model)
            }
            .padding(.horizontal, 16)
        }
    }

    /// Soft glass at the page's top and bottom edges: content scrolls under
    /// a blur that fades out, and the edges stay put with the buttons.
    private var edgeGlass: some View {
        VStack(spacing: 0) {
            Rectangle().fill(.ultraThinMaterial)
                .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
                .frame(height: Self.windowInsets.top + 64)
            Spacer(minLength: 0)
            Rectangle().fill(.ultraThinMaterial)
                .mask(LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom))
                .frame(height: Self.windowInsets.bottom + 28)
        }
        .allowsHitTesting(false)
        .opacity(model.destination == .review ? 0 : 1)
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
