#if os(iOS)
import ScrobblemaxxCore
import SwiftUI

/// Love/hate and delivery state, kept small so rows stay calm. Shows nothing for a plain listen.
struct StatusGlyph: View {
    let entry: ListenEntry

    var body: some View {
        Image(systemName: symbol ?? "circle")
            .foregroundStyle(color)
            .opacity(symbol == nil ? 0 : 1)
            .accessibilityLabel(label)
            .accessibilityHidden(symbol == nil)
    }

    private var symbol: String? {
        if entry.feedback == .love { return "heart.fill" }
        if entry.feedback == .hate { return "heart.slash.fill" }
        if entry.isPending { return "clock" }
        if entry.isFailed { return "exclamationmark.triangle.fill" }
        return nil
    }

    private var color: Color {
        if entry.feedback == .love { return .pink }
        if entry.isFailed && entry.feedback == .none { return .orange }
        return .secondary
    }

    private var label: String {
        if entry.feedback == .love { return "Loved" }
        if entry.feedback == .hate { return "Hated" }
        if entry.isPending { return "Waiting to send" }
        return "Rejected"
    }
}
#endif
