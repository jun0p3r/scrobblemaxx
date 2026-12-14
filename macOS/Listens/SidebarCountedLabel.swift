import SwiftUI

/// A sidebar group label with a trailing item count, like Feed (3) and Explore (7).
struct SidebarCountedLabel: View {
    let title: String
    let symbol: String
    let count: Int

    var body: some View {
        HStack {
            Label(title, systemImage: symbol)
            Spacer()
            Text(count, format: .number)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}
