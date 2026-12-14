import SwiftUI

extension EnvironmentValues {
    /// The Listens window's page cache. `nil` outside the window, where pages simply load every time.
    @Entry var pageDataCache: PageDataCache?
}
