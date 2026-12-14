import DesignKit
import Features
import SwiftUI

/// The iPhone shell, modelled on the Claude app: the side panel sits under
/// the item view, and opening it pushes the item view aside, dimmed, with
/// rounded corners. An edge swipe opens it; a swipe left or a tap on the
/// visible item view closes it.
struct PhoneShell: View {
    @Bindable var model: AppModel
    @GestureState private var dragX: CGFloat = 0

    private static let peek: CGFloat = 64
    private static let spring = Animation.spring(duration: 0.32, bounce: 0)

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
                    .offset(x: -40 * (1 - progress))
                    .opacity(0.4 + 0.6 * progress)
                main(progress: progress)
                    .padding(.top, Self.windowInsets.top)
                    .padding(.bottom, Self.windowInsets.bottom)
                    .frame(width: geometry.size.width)
                    .frame(maxHeight: .infinity)
                    .background(pageColor)
                    .clipShape(Theme.shape(36 * progress))
                    // The item view steps back: slightly smaller, dimmed, rounded, a soft shadow.
                    .scaleEffect(1 - 0.06 * progress, anchor: .trailing)
                    .shadow(color: .black.opacity(0.2 * progress), radius: 24, x: -4)
                    .overlay { if progress > 0.01 { closeLayer(progress: progress, panelWidth: panelWidth) } }
                    .offset(x: progress * panelWidth)
                if !model.isPanelOpen { edgeStrip }
            }
            .animation(Self.spring, value: model.isPanelOpen)
            .animation(Self.spring, value: dragX == 0)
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
                .opacity(max(0, 1 - Double(progress) * 2))
            }
        }
    }

    /// While the panel is open the item view is a dimmed, inert surface:
    /// a tap or a swipe left brings it back.
    private func closeLayer(progress: CGFloat, panelWidth: CGFloat) -> some View {
        Theme.foreground.opacity(0.22 * progress)
            .contentShape(Rectangle())
            .onTapGesture { model.isPanelOpen = false }
            .gesture(
                DragGesture(minimumDistance: 8)
                    .updating($dragX) { value, state, _ in state = min(0, value.translation.width) }
                    .onEnded { value in
                        if value.translation.width < -60 || value.predictedEndTranslation.width < -panelWidth / 2 {
                            model.isPanelOpen = false
                        }
                    })
    }

    private var edgeStrip: some View {
        Color.clear
            .frame(width: 24)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 6)
                    .updating($dragX) { value, state, _ in state = max(0, value.translation.width) }
                    .onEnded { value in
                        if value.translation.width > 60 || value.predictedEndTranslation.width > 200 {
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
