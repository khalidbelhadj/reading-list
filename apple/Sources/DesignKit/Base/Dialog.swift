import SwiftUI

extension View {
    /// The destructive confirmation: the system alert with Cancel and one
    /// destructive action. No corner close button; the actions are the only
    /// way out. Anything bigger than a field is its own view.
    public func confirmDestructive(
        _ title: String, message: String, actionTitle: String = "Delete", isPresented: Binding<Bool>,
        action: @escaping () -> Void
    ) -> some View {
        alert(title, isPresented: isPresented) {
            Button("Cancel", role: .cancel) {}
            Button(actionTitle, role: .destructive, action: action)
        } message: {
            Text(message)
        }
    }
}
