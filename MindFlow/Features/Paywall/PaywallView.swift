import StoreKit
import SwiftUI

/// The system subscription store with MindFlow Premium's pitch on top. StoreKit
/// draws the plans, prices, trial terms, purchase and restore.
struct PaywallView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SubscriptionStoreView(productIDs: SubscriptionStore.productIDs) {
            PaywallHeader()
        }
        .subscriptionStoreControlStyle(.prominentPicker)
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

private struct PaywallHeader: View {
    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 14) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 84, height: 84)
                    .accessibilityHidden(true)
                Text("MindFlow \(Text("Premium").foregroundStyle(.tint))")
                    .font(.largeTitle.bold())
                Text("Deeper lessons whenever you want them.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: 18) {
                PremiumFeature(
                    symbol: "sparkles",
                    title: "Full lessons by Gemini",
                    detail: "Richer, more accurate lessons on any topic, at any level."
                )
                PremiumFeature(
                    symbol: "iphone.gen3",
                    title: "On every device",
                    detail: "Unlimited answers, even where Apple Intelligence isn't available."
                )
                PremiumFeature(
                    symbol: "doc.viewfinder",
                    title: "Photos and PDFs",
                    detail: "Snap your notes or add a document, and learn from it."
                )
                PremiumFeature(
                    symbol: "waveform",
                    title: "Pronunciation feedback",
                    detail: "In language paths, say a phrase and hear exactly what to work on."
                )
                PremiumFeature(
                    symbol: "lock.shield",
                    title: "Still private",
                    detail: "Only the conversation you're in is sent, and on-device features stay free."
                )
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .frame(maxWidth: 540)
    }
}

private struct PremiumFeature: View {
    let symbol: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .symbolRenderingMode(.hierarchical)
                .frame(width: 34)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    PaywallView()
        .environment(SubscriptionStore(listen: false))
}
