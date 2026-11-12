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

/// Laid out like the welcome screen: logo and title on the left, then
/// each feature with its icon beside the title and the detail below.
private struct PaywallHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 16) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 56, height: 56)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("MindFlow \(Text("Premium").foregroundStyle(.tint))")
                        .font(.largeTitle.bold())
                    Text("Deeper lessons whenever you want them.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                FeatureRow(
                    symbol: "sparkles",
                    title: "Full lessons by Gemini",
                    detail: "Richer, more accurate lessons on any topic, at any level."
                )
                Divider().padding(.vertical, 16)
                FeatureRow(
                    symbol: "iphone.gen3",
                    title: "On every device",
                    detail: "Unlimited answers, even where Apple Intelligence isn't available."
                )
                Divider().padding(.vertical, 16)
                FeatureRow(
                    symbol: "doc.viewfinder",
                    title: "Photos and PDFs",
                    detail: "Snap your notes or add a document, and learn from it."
                )
                Divider().padding(.vertical, 16)
                FeatureRow(
                    symbol: "waveform",
                    title: "Pronunciation feedback",
                    detail: "In language paths, say a phrase and hear exactly what to work on."
                )
                Divider().padding(.vertical, 16)
                FeatureRow(
                    symbol: "lock.shield",
                    title: "Still private",
                    detail: "Only the conversation you're in is sent, and on-device features stay free."
                )
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 28)
        .padding(.top, 32)
        .padding(.bottom, 8)
        .frame(maxWidth: 560)
    }
}

/// The plans as cards, the longer one showing what it saves against the
/// monthly price, then StoreKit's own subscribe button.
private struct PlanPickerStyle: SubscriptionStoreControlStyle {
    typealias Placement = PickerSubscriptionStoreControlStyle.Placement

    func makeBody(configuration: Configuration) -> some View {
        let options = configuration.options
        // The shortest plan is what the others are compared with.
        let base = options
            .compactMap { option in option.subscriptionPeriod.flatMap(\.months).map { (price: option.subscription.price, months: $0) } }
            .min { $0.months < $1.months }

        SubscriptionPicker(configuration) { option in
            let months = option.subscriptionPeriod?.months
            let savings = base.flatMap { base in
                months.flatMap {
                    SubscriptionStore.savingsPercent(
                        price: option.subscription.price, months: $0,
                        comparedTo: base.price, baseMonths: base.months
                    )
                }
            }
            PlanRow(option: option, months: months, savings: savings)
        } confirmation: { option in
            SubscribeButton(option)
        }
    }
}

private struct PlanRow: View {
    let option: SubscriptionStoreControlStyleConfiguration.PickerOption
    let months: Int?
    let savings: Int?

    private var product: Product { option.subscription }

    /// What the plan costs a month, for plans longer than one.
    private var monthlyPrice: String? {
        guard let months, months > 1 else { return nil }
        return (product.price / Decimal(months)).formatted(product.priceFormatStyle)
    }

    private var periodPrice: LocalizedStringKey {
        switch months {
        case 1: "\(product.displayPrice) a month"
        case 12: "\(product.displayPrice) a year"
        default: "\(product.displayPrice)"
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: option.isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(option.isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(product.displayName)
                        .font(.headline)
                    if let savings {
                        Text("Save \(savings)%")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(.tint, in: .capsule)
                    }
                }
                Text(periodPrice)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if let monthlyPrice {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(monthlyPrice)
                        .font(.headline)
                    Text("a month")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy, value: option.isSelected)
    }
}

#Preview {
    PaywallView()
        .environment(SubscriptionStore(listen: false))
}
