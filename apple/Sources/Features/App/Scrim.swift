import DesignKit
import SwiftUI

/// The one dimming behind anything that floats over the Mac window (the
/// palette): 20% black in both themes, over the sidebar too. A tap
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
