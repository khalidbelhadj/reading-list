import SwiftUI

/// The clear layer behind anything that floats over the Mac window (the
/// palette): it leaves the window undimmed, over the sidebar too, and a tap
/// outside the panel dismisses it.
struct DismissLayer: View {
    let onTap: () -> Void

    var body: some View {
        Color.clear
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
    }
}
