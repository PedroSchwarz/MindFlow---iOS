import Foundation
import Observation
import StoreKit

/// Whether the learner has MindFlow Premium, from StoreKit's verified
/// entitlements. The app trusts this for the UI; the Gemini proxy checks the
/// signed transaction itself before release.
@Observable
final class SubscriptionStore {
    /// Must match the products in App Store Connect and `MindFlow.storekit`.
    static let productIDs = [
        "com.pedroschwarz.mindflow.premium.yearly",
        "com.pedroschwarz.mindflow.premium.monthly",
    ]

    private(set) var hasPremium = false

    @ObservationIgnored private var updates: Task<Void, Never>?

    /// With `listen`, follows renewals, refunds and purchases made on other
    /// devices or outside the app.
    init(listen: Bool = true) {
        guard listen else { return }
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self?.refresh()
            }
        }
        Task { await refresh() }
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
    }
}
