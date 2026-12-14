import SwiftUI

/// Round icon button for the menu-bar panel footer: Liquid Glass on macOS 26, material before.
struct FooterCircleButton: View {
    let title: String
    let symbol: String
    let help: String
    let glassID: String
    let namespace: Namespace.ID
    let action: () -> Void

    var body: some View {
        if #available(macOS 26, *) {
            Button(action: action) { label }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .glassEffectID(glassID, in: namespace)
                .help(help)
        } else {
            LegacyCircleButton(action: action) { label }
                .help(help)
        }
    }

    private var label: some View {
        Label(title, systemImage: symbol)
            .labelStyle(.iconOnly)
            .font(.system(size: 13, weight: .semibold))
            .frame(width: 30, height: 30)
            .contentShape(.circle)
    }
}
