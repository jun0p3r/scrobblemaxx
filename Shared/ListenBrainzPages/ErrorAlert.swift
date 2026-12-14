import SwiftUI

extension View {
    /// Shows `message` in an alert with an OK button while it is non-nil, and clears it on dismiss.
    /// (`alert(_:item:)` would do this directly, but it needs the Xcode 27 SDK and CI builds with 26.)
    func errorAlert(_ title: String, message: Binding<String?>) -> some View {
        alert(
            title,
            isPresented: Binding(
                get: { message.wrappedValue != nil },
                set: { if !$0 { message.wrappedValue = nil } }
            ),
            presenting: message.wrappedValue
        ) { _ in
        } message: { text in
            Text(text)
        }
    }
}
