import SwiftUI

/// A ListenBrainz user with an optional trailing detail, linking to their profile.
struct UserRow: View {
    @Environment(\.openURL) private var openURL
    let name: String
    let url: URL?
    var detail: String?
    var similarity: Double?

    var body: some View {
        Button(action: open) {
            HStack(spacing: 10) {
                Image(systemName: "person.crop.circle")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(name)
                Spacer(minLength: 8)
                if let similarity {
                    ProgressView(value: similarity)
                        .frame(width: 120)
                        .accessibilityLabel("Similarity")
                        .accessibilityValue(Text(similarity, format: .percent.precision(.fractionLength(0))))
                    Text(similarity, format: .percent.precision(.fractionLength(0)))
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 40, alignment: .trailing)
                }
                if let detail {
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
                Image(systemName: "arrow.up.right.square")
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(url == nil)
        .help("Open \(name)'s profile")
        .padding(.vertical, 2)
    }

    private func open() {
        guard let url else { return }
        openURL(url)
    }
}
