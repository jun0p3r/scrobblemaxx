#if os(iOS) && DEBUG
import ScrobblemaxxCore
import SwiftUI

#Preview {
    let scanner = IOSLibraryScanner()
    let model = ListensBrowserModel(coordinator: scanner.coordinator)
    model.showSample(ListensBrowserModel.sampleListens, serverCount: 2_344, feedback: ["sample-0": .love])
    return ListensView(model: model).environmentObject(scanner)
}
#endif
