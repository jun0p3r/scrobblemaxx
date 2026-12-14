import SwiftUI

/// A large number (or word) with a caption, for report totals.
struct StatTile: View {
    let value: Text
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            value.font(.title.bold()).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }
}
