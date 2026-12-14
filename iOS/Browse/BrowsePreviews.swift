#if os(iOS) && DEBUG
import ScrobblemaxxCore
import SwiftUI

#Preview {
    BrowseView(coordinator: ScrobbleCoordinator(), openSettings: {})
}
#endif
