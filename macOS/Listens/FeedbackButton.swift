import ScrobblemaxxCore
import SwiftUI

/// Love or hate toggle for a listen. Disabled until the server has the listen.
struct FeedbackButton: View {
    let value: ListenFeedback
    let entry: ListenEntry
    @ObservedObject var model: ListensBrowserModel

    private var isOn: Bool { entry.feedback == value }
    private var name: String { value == .love ? "Love" : "Hate" }
    private var symbol: String {
        switch (value, isOn) {
        case (.love, true): "heart.fill"
        case (.love, false): "heart"
        case (_, true): "heart.slash.fill"
        case (_, false): "heart.slash"
        }
    }

    var body: some View {
        Button(action: toggle) {
            Label(isOn ? "Remove \(name)" : name, systemImage: symbol)
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.plain)
        .disabled(entry.recordingMSID == nil)
        .help(entry.recordingMSID == nil ? "Available once \(model.sourceName) has this listen" : name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func toggle() {
        Task { await model.toggleFeedback(value, for: entry) }
    }
}
