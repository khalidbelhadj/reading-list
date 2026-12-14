import DesignKit
import SwiftUI

/// The one dimming behind anything that floats over the Mac window (the
/// palette, New item): 20% black in both themes, over the sidebar too. A tap
/// outside the panel dismisses it.
struct Scrim: View {
    let onTap: () -> Void

    var body: some View {
        Color.black.opacity(0.2)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .transition(.opacity)
    }
}

#if os(macOS)
    /// New item on the Mac: the capture form on a surface card centred high
    /// in the window, over the shared scrim.
    public struct CaptureOverlay: View {
        let model: AppModel

        public init(model: AppModel) { self.model = model }

        public var body: some View {
            ZStack(alignment: .top) {
                Scrim { model.isCapturing = false }
                CaptureSheet(model: model)
                    .fixedSize(horizontal: false, vertical: true)
                    .background(Theme.surface, in: Theme.surfaceShape)
                    .surfaceEdge()
                    .padding(.top, 96)
            }
        }
    }
#endif
