import SwiftUI

extension Demo {
    /// Every demo on the board, in the order the sections list them.
    static let all: [Demo] = foundations + base1 + base2 + palette + app + math + phone + macOnly

    #if os(macOS)
        private static let macOnly: [Demo] = [
            Demo(
                "Sidebar",
                description:
                    "A frost sidebar resizable from its right edge (Mac only): drag to resize, double-click the edge to reset."
            ) {
                KitSidebar(defaultWidth: 200, minWidth: 140, maxWidth: 320) {
                    Text("Drag the right edge")
                        .textStyle(.small)
                        .foregroundStyle(Theme.mutedForeground)
                        .padding(12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 240)
                .background(DemoBackdrop())
                .clipShape(Theme.surfaceShape)
            }
        ]
    #else
        private static let macOnly: [Demo] = []
    #endif
}
