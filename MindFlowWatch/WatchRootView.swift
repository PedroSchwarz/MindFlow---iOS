import SwiftUI

/// The app for Premium learners, the offer for everyone else, and nothing
/// until StoreKit has said which.
struct WatchRootView: View {
    @Environment(SubscriptionStore.self) private var subscriptions

    private var hasPremium: Bool {
        #if DEBUG
        // Launch with `-WatchPremium YES` to skip the purchase.
        if UserDefaults.standard.bool(forKey: "WatchPremium") { return true }
        #endif
        return subscriptions.hasPremium
    }

    var body: some View {
        if hasPremium {
            WatchHomeView()
        } else if subscriptions.hasLoaded {
            PremiumGateView()
        } else {
            ProgressView()
        }
    }
}
