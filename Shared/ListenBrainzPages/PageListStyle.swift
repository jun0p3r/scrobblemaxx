import SwiftUI

extension View {
    /// The list style for ListenBrainz pages: inset with alternating rows on the Mac, plain on iOS.
    func pageListStyle() -> some View {
        #if os(macOS)
        listStyle(.inset(alternatesRowBackgrounds: true))
        #else
        listStyle(.plain)
        #endif
    }
}
