import StoreKit
import SwiftUI

/// The plans as cards, the longer one showing what it saves against the
/// monthly price, then StoreKit's own subscribe button.
struct PlanPickerStyle: SubscriptionStoreControlStyle {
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
