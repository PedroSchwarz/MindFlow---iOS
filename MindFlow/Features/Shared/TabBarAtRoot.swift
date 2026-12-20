import SwiftUI

extension View {
    /// For a tab's root screen: insists on the tab bar while nothing is
    /// pushed. A lesson hides the bar, and swiping back while its zoom is
    /// still opening left the bar hidden for good; with nothing asked for
    /// here, the system never brought it back.
    func tabBarShownAtRoot(_ isAtRoot: Bool) -> some View {
        toolbarVisibility(isAtRoot ? .visible : .automatic, for: .tabBar)
    }
}
