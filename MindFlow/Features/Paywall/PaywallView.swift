import StoreKit
import SwiftUI

/// The system subscription store with MindFlow Premium's pitch on top. StoreKit
/// draws the plans, prices, trial terms, purchase and restore.
///
/// A minor gets `PremiumUnavailableView` instead, wherever Premium is offered.
struct PaywallView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(AIRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if router.age == .minor {
            PremiumUnavailableView()
        } else {
            store
        }
    }

    private var store: some View {
        SubscriptionStoreView(productIDs: SubscriptionStore.productIDs) {
            PaywallHeader()
        }
        // The subscribe button stays in view while the features scroll.
        .subscriptionStoreControlStyle(PlanPickerStyle(), placement: .buttonsInBottomBar)
        .subscriptionStoreButtonLabel(.multiline)
        .storeButton(.visible, for: .restorePurchases)
        .storeButton(.visible, for: .cancellation)
        // Terms and privacy links under the plans, as App Review requires.
        .storeButton(.visible, for: .policies)
        .subscriptionStorePolicyDestination(url: AppLinks.terms, for: .termsOfService)
        .subscriptionStorePolicyDestination(url: AppLinks.privacy, for: .privacyPolicy)
        .onInAppPurchaseCompletion { _, result in
            if case .success(.success) = result {
                await subscriptions.refresh()
                dismiss()
            }
        }
        .onChange(of: subscriptions.hasPremium) { _, hasPremium in
            // Restored, or bought on another device meanwhile.
            if hasPremium { dismiss() }
        }
    }
}

#Preview {
    PaywallView()
        .environment(SubscriptionStore(listen: false))
        .environment(AIRouter(cloud: nil))
}
