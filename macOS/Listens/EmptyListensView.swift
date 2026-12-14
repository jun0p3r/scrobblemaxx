import SwiftUI

/// Empty, loading, and error state for the Listens pane. (`ContentUnavailableView` needs macOS 14.)
struct EmptyListensView: View {
    let isLoading: Bool
    let isFiltered: Bool
    let errorMessage: String?

    var body: some View {
        VStack(spacing: 8) {
            if isLoading {
                ProgressView()
            } else {
                Image(systemName: isFiltered ? "magnifyingglass" : "music.note.list")
                    .font(.largeTitle)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
                Text(isFiltered ? "No Matching Listens" : "No Listens Yet")
                    .font(.headline)
                Text(message)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var message: String {
        if let errorMessage { return errorMessage }
        return isFiltered
            ? "Try a different search or filter."
            : "Songs you play in Apple Music will show up here once they're scrobbled."
    }
}
