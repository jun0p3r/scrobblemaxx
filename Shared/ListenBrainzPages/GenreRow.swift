import ScrobblemaxxCore
import SwiftUI

/// A genre with a bar showing its share of the year's listening.
struct GenreRow: View {
    let genre: GenreShare

    var body: some View {
        HStack(spacing: 10) {
            Text(genre.genre.capitalized)
                .frame(minWidth: 110, alignment: .leading)
                .lineLimit(1)
            ProgressView(value: min(genre.genreCountPercent, 100), total: 100)
                .accessibilityHidden(true)
            Text(genre.genreCountPercent / 100, format: .percent.precision(.fractionLength(1)))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 48, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }
}
