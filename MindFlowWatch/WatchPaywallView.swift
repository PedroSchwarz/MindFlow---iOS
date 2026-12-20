import StoreKit
import SwiftUI

/// The system subscription store, as on iPhone: StoreKit draws the plans,
/// prices, trial terms, purchase and restore.
struct WatchPaywallView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SubscriptionStoreView(productIDs: SubscriptionStore.productIDs) {
            VStack(spacing: 4) {
                Text("MindFlow \(Text("Premium").foregroundStyle(.tint))")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("Deeper lessons whenever you want them.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .storeButton(.visible, for: .restorePurchases)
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
    WatchPaywallView()
        .environment(SubscriptionStore(listen: false))
}
