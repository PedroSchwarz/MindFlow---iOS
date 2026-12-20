import Foundation
import Observation
import StoreKit

/// Whether the learner has MindFlow Premium, from StoreKit's verified
/// entitlements.
@Observable
final class SubscriptionStore {
    /// Must match the products in App Store Connect and `MindFlow.storekit`.
    static let productIDs = [
        "com.pedroschwarz.mindflow.premium.yearly",
        "com.pedroschwarz.mindflow.premium.monthly",
    ]

    private(set) var hasPremium = false
    /// False until the entitlements have been read once, so a screen that
    /// is Premium-only can wait instead of flashing its locked state.
    private(set) var hasLoaded = false

    @ObservationIgnored private var updates: Task<Void, Never>?

    /// With `listen`, follows renewals, refunds and purchases made on other
    /// devices or outside the app.
    init(listen: Bool = true) {
        guard listen else { return }
        updates = Task { [weak self] in
            await self?.refresh()
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self?.refresh()
            }
        }
    }

    isolated deinit {
        updates?.cancel()
    }

    /// Re-reads the current entitlements: after a purchase, a restore, or
    /// when the app comes back to the foreground.
    func refresh() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  Self.productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil
            else { continue }
            active = true
        }
        hasPremium = active
        hasLoaded = true
    }

    /// How much a plan saves over paying for `months` of a shorter plan, in
    /// whole percent rounded down, or nil when it saves nothing.
    nonisolated static func savingsPercent(
        price: Decimal, months: Int, comparedTo basePrice: Decimal, baseMonths: Int
    ) -> Int? {
        guard months > baseMonths, baseMonths > 0, basePrice > 0 else { return nil }
        let full = basePrice / Decimal(baseMonths) * Decimal(months)
        var fraction = (full - price) / full * 100
        var percent = Decimal()
        NSDecimalRound(&percent, &fraction, 0, .down)
        let value = NSDecimalNumber(decimal: percent).intValue
        return value >= 1 ? value : nil
    }
}

extension Product.SubscriptionPeriod {
    /// The period in months, for monthly and yearly plans.
    nonisolated var months: Int? {
        switch unit {
        case .month: value
        case .year: value * 12
        default: nil
        }
    }
}
