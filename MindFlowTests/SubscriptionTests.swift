import Foundation
import Testing
@testable import MindFlow

struct SubscriptionTests {
    @Test func yearlySavingsAreRoundedDown() {
        // 12 × 19.99 = 239.88; 99.99 saves 58.3%.
        #expect(SubscriptionStore.savingsPercent(price: 99.99, months: 12, comparedTo: 19.99, baseMonths: 1) == 58)
    }

    @Test func noSavingsForTheBasePlanOrAPricierOne() {
        #expect(SubscriptionStore.savingsPercent(price: 19.99, months: 1, comparedTo: 19.99, baseMonths: 1) == nil)
        #expect(SubscriptionStore.savingsPercent(price: 250, months: 12, comparedTo: 19.99, baseMonths: 1) == nil)
    }
}
