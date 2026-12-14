import ScrobblemaxxCore
import SwiftUI

/// The visible part of a ranked row: rank, optional cover, title, subtitle, and listen count.
struct RankedRowLabel: View {
    let rank: Int
    let title: String
    var subtitle: String?
    var art: CoverArtRef?
    var showsArt = true
    let count: Int

    var body: some View {
        HStack(spacing: 10) {
            Text(rank, format: .number)
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 22, alignment: .trailing)
            if showsArt {
                CoverArtImage(art: art, size: 32)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).lineLimit(1)
                if let subtitle {
                    Text(subtitle).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Text("^[\(count) listen](inflect: true)")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
