#if DEBUG
import ScrobblemaxxCore
import SwiftUI

@MainActor
private func previewBrowser(mode: ListensViewMode) -> some View {
    UserDefaults.standard.set(mode.rawValue, forKey: "listensViewMode")
    let engine = ScrobbleEngine()
    let model = ListensBrowserModel(coordinator: engine.coordinator)
    model.showSample(ListensBrowserModel.sampleListens, serverCount: 2_344, feedback: ["sample-0": .love])
    return ListensBrowserView(model: model)
        .environmentObject(engine)
        .frame(width: 900, height: 480)
}

#Preview("List") { previewBrowser(mode: .list) }
#Preview("Artwork") { previewBrowser(mode: .fat) }
#endif
