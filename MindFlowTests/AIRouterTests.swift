import Foundation
import Testing
@testable import MindFlow

@Suite struct AIRouterTests {
    private func router(
        onDevice: AppleModelProvider.Status,
        premium: Bool = false,
        allowsCloud: Bool = true,
        cloudAvailable: Bool = true,
        freeLeft: Int = CloudAllowance.monthlyLimit
    ) -> AIRouter {
        let defaults = UserDefaults(suiteName: "AIRouterTests-\(UUID().uuidString)")!
        let allowance = CloudAllowance(defaults: defaults)
        for _ in 0..<(CloudAllowance.monthlyLimit - freeLeft) { allowance.consume() }
        let router = AIRouter(
            defaults: defaults,
            allowance: allowance,
            onDeviceStatus: { onDevice },
            cloudAvailable: { cloudAvailable }
        )
        router.hasPremium = premium
        router.allowsCloud = allowsCloud
        return router
    }

    @Test func cloudWaitsForTheLearnersChoice() throws {
        let router = AIRouter(
            defaults: UserDefaults(suiteName: "AIRouterTests-\(UUID().uuidString)")!,
            onDeviceStatus: { .available },
            cloudAvailable: { true }
        )
        router.hasPremium = true
        #expect(!router.allowsCloud)
        #expect(!router.hasChosenCloud)
        #expect(try router.provider(for: .answer(.student), inputLength: 100).kind == .onDevice, "nothing is sent yet")

        router.allowsCloud = true
        #expect(router.hasChosenCloud)
        #expect(try router.provider(for: .answer(.student), inputLength: 100).kind == .cloud)
    }

    @Test func remembersTheChoice() {
        let defaults = UserDefaults(suiteName: "AIRouterTests-\(UUID().uuidString)")!
        AIRouter(defaults: defaults, onDeviceStatus: { .available }, cloudAvailable: { false }).allowsCloud = false
        let later = AIRouter(defaults: defaults, onDeviceStatus: { .available }, cloudAvailable: { false })
        #expect(later.hasChosenCloud)
        #expect(!later.allowsCloud)
    }

    // MARK: Premium

    @Test func premiumLessonsGoToTheCloud() throws {
        let provider = try router(onDevice: .available, premium: true).provider(for: .answer(.student), inputLength: 100)
        #expect(provider.kind == .cloud)
    }

    @Test func premiumPlansPathsInTheCloud() throws {
        let provider = try router(onDevice: .available, premium: true).provider(for: .plan, inputLength: 40)
        #expect(provider.kind == .cloud)
    }

    @Test func freePlansPathsOnDevice() throws {
        let provider = try router(onDevice: .available).provider(for: .plan, inputLength: 40)
        #expect(provider.kind == .onDevice)
    }

    @Test(arguments: [AITask.quiz, .explain, .followUp, .answer(.quick)])
    func premiumKeepsEverythingElseOnDevice(task: AITask) throws {
        let provider = try router(onDevice: .available, premium: true).provider(for: task, inputLength: 100)
        #expect(provider.kind == .onDevice)
    }

    @Test func premiumSendsLongInputToTheCloud() throws {
        let provider = try router(onDevice: .available, premium: true)
            .provider(for: .quiz, inputLength: AppleModelProvider.onDeviceInputBudget + 1)
        #expect(provider.kind == .cloud)
    }

    @Test func premiumWithoutTheDeviceModelUsesTheCloudWithoutSpending() throws {
        let router = router(onDevice: .deviceNotEligible, premium: true)
        #expect(try router.provider(for: .quiz, inputLength: 100).kind == .cloud)
        #expect(router.allowance.remaining == CloudAllowance.monthlyLimit)
    }

    @Test func premiumRespectsCloudBeingOff() throws {
        let provider = try router(onDevice: .available, premium: true, allowsCloud: false)
            .provider(for: .answer(.expert), inputLength: 100)
        #expect(provider.kind == .onDevice)
    }

    // MARK: Free

    @Test func freeLessonsStayOnDevice() throws {
        let router = router(onDevice: .available)
        #expect(try router.provider(for: .answer(.student), inputLength: 100).kind == .onDevice)
        #expect(router.allowance.remaining == CloudAllowance.monthlyLimit)
    }

    @Test func freeLongInputStaysOnDevice() throws {
        let provider = try router(onDevice: .available)
            .provider(for: .followUp, inputLength: AppleModelProvider.onDeviceInputBudget * 3)
        #expect(provider.kind == .onDevice, "it trims history rather than spending cloud answers")
    }

    @Test func freeWithoutAppleIntelligenceSpendsTheAllowance() throws {
        let router = router(onDevice: .deviceNotEligible)
        #expect(try router.provider(for: .quiz, inputLength: 100).kind == .cloud)
        #expect(router.allowance.remaining == CloudAllowance.monthlyLimit - 1)
    }

    @Test func freeAllowanceUsedUpNeedsPremium() {
        #expect(throws: AIError.needsPremium) {
            try router(onDevice: .deviceNotEligible, freeLeft: 0).provider(for: .quiz, inputLength: 100)
        }
    }

    // MARK: Photos without text

    @Test func aPictureGoesToTheCloudEvenWithTheDeviceModel() throws {
        let router = router(onDevice: .available)
        #expect(try router.provider(for: .answer(.quick), inputLength: 10, needsVision: true).kind == .cloud)
        #expect(router.allowance.remaining == CloudAllowance.monthlyLimit - 1, "free learners spend an answer")
    }

    @Test func aPictureNeedsCloudOn() {
        #expect(throws: AIError.imageNeedsCloud) {
            try router(onDevice: .available, allowsCloud: false).provider(for: .answer(.quick), inputLength: 10, needsVision: true)
        }
    }

    @Test func aPictureIsUnlimitedWithPremium() throws {
        let router = router(onDevice: .available, premium: true, freeLeft: 0)
        #expect(try router.provider(for: .followUp, inputLength: 10, needsVision: true).kind == .cloud)
    }

    // MARK: Pronunciation

    @Test func pronunciationIsPremiumOnly() {
        #expect(throws: AIError.premiumFeature) {
            try router(onDevice: .available).pronunciationProvider()
        }
        #expect(throws: Never.self) {
            try router(onDevice: .available, premium: true).pronunciationProvider()
        }
    }

    @Test func pronunciationNeverSpendsTheFreeAllowance() {
        let router = router(onDevice: .deviceNotEligible)
        _ = try? router.pronunciationProvider()
        #expect(router.allowance.remaining == CloudAllowance.monthlyLimit)
    }

    @Test func pronunciationFallsBackToTheDeviceWithCloudOff() throws {
        let provider = try router(onDevice: .available, premium: true, allowsCloud: false).pronunciationProvider()
        #expect(provider.model == .onDevice)
    }

    @Test func pronunciationPrefersTheCloud() throws {
        #expect(try router(onDevice: .available, premium: true).pronunciationProvider().model == .privateCloud)
    }

    @Test func pronunciationNeedsSomeModel() {
        #expect(throws: AIError.unavailable) {
            try router(onDevice: .deviceNotEligible, premium: true, cloudAvailable: false).pronunciationProvider()
        }
    }

    // MARK: Private Cloud Compute

    @Test func theCloudIsPrivateCloudCompute() throws {
        let router = router(onDevice: .available, premium: true)
        let lesson = try router.provider(for: .answer(.student), inputLength: 100)
        #expect((lesson as? AppleModelProvider)?.model == .privateCloud)
        let picture = try router.provider(for: .followUp, inputLength: 10, needsVision: true)
        #expect((picture as? AppleModelProvider)?.model == .privateCloud)
    }

    @Test func withoutPrivateCloudComputeLessonsStayOnDevice() throws {
        let router = router(onDevice: .available, premium: true, cloudAvailable: false)
        #expect(!router.isCloudAvailable)
        #expect(try router.provider(for: .answer(.student), inputLength: 100).kind == .onDevice)
    }

    // MARK: Nothing can take it

    @Test func failsWhenCloudIsOffOrMissing() {
        #expect(throws: AIError.unavailable) {
            try router(onDevice: .appleIntelligenceOff, allowsCloud: false).provider(for: .quiz, inputLength: 100)
        }
        #expect(throws: AIError.unavailable) {
            try router(onDevice: .deviceNotEligible, premium: true, cloudAvailable: false)
                .provider(for: .answer(.expert), inputLength: 100)
        }
    }
}

@Suite struct CloudAllowanceTests {
    final class Clock {
        var now: Date
        init(_ now: Date) { self.now = now }
    }

    private let calendar = Calendar(identifier: .gregorian)

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    @Test func countsDownAndPersists() {
        let defaults = UserDefaults(suiteName: "CloudAllowanceTests-\(UUID().uuidString)")!
        let clock = Clock(date(2026, 11, 3))
        let allowance = CloudAllowance(defaults: defaults, now: { clock.now }, calendar: calendar)

        allowance.consume()
        allowance.consume()

        #expect(allowance.remaining == CloudAllowance.monthlyLimit - 2)
        let reopened = CloudAllowance(defaults: defaults, now: { clock.now }, calendar: calendar)
        #expect(reopened.remaining == CloudAllowance.monthlyLimit - 2)
    }

    @Test func startsOverInANewMonth() {
        let defaults = UserDefaults(suiteName: "CloudAllowanceTests-\(UUID().uuidString)")!
        let clock = Clock(date(2026, 11, 30))
        let allowance = CloudAllowance(defaults: defaults, now: { clock.now }, calendar: calendar)
        for _ in 0..<CloudAllowance.monthlyLimit { allowance.consume() }
        #expect(allowance.remaining == 0)

        clock.now = date(2026, 12, 1)
        #expect(allowance.remaining == CloudAllowance.monthlyLimit)

        allowance.consume()
        #expect(allowance.remaining == CloudAllowance.monthlyLimit - 1)
    }
}
