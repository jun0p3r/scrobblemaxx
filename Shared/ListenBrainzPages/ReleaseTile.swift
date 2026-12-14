import ScrobblemaxxCore
import SwiftUI

/// Cover art with a title and subtitle underneath, for release grids.
struct ReleaseTile: View {
    let art: CoverArtRef?
    let title: String
    let subtitle: String
    var detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            CoverArtImage(art: art, size: 150)
            Text(title).fontWeight(.medium).lineLimit(1)
            Text(subtitle).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.tertiary).lineLimit(1)
            }
        }
        .frame(width: 150, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
