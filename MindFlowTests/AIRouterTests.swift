import Foundation
import Testing
@testable import MindFlow

@Suite struct AIRouterTests {
    private func router(
        onDevice: OnDeviceProvider.Status,
        premium: Bool = false,
        allowsCloud: Bool = true,
        age: CloudAge? = .adult,
        cloudConfigured: Bool = true,
        freeLeft: Int = CloudAllowance.monthlyLimit
    ) -> AIRouter {
        let defaults = UserDefaults(suiteName: "AIRouterTests-\(UUID().uuidString)")!
        let allowance = CloudAllowance(defaults: defaults)
        for _ in 0..<(CloudAllowance.monthlyLimit - freeLeft) { allowance.consume() }
        let router = AIRouter(
            cloud: cloudConfigured ? GeminiProvider(modelName: "gemini-test") : nil,
            defaults: defaults,
            allowance: allowance,
            onDeviceStatus: { onDevice }
        )
        router.hasPremium = premium
        router.allowsCloud = allowsCloud
        if let age { router.confirmAge(age) }
        return router
    }

    @Test func cloudWaitsForTheLearnersChoice() throws {
        let router = AIRouter(
            cloud: GeminiProvider(modelName: "gemini-test"),
            defaults: UserDefaults(suiteName: "AIRouterTests-\(UUID().uuidString)")!,
            onDeviceStatus: { .available }
        )
        router.hasPremium = true
        #expect(!router.allowsCloud)
        #expect(!router.hasChosenCloud)
        #expect(try router.provider(for: .answer(.student), inputLength: 100).kind == .onDevice, "nothing is sent yet")

        router.allowsCloud = true
        router.confirmAge(.adult)
        #expect(router.hasChosenCloud)
        #expect(try router.provider(for: .answer(.student), inputLength: 100).kind == .cloud)
    }

    @Test func remembersTheAge() {
        let defaults = UserDefaults(suiteName: "AIRouterTests-\(UUID().uuidString)")!
        AIRouter(cloud: nil, defaults: defaults, onDeviceStatus: { .available }).confirmAge(.minor)
        #expect(AIRouter(cloud: nil, defaults: defaults, onDeviceStatus: { .available }).age == .minor)
    }

    @Test func remembersTheChoice() {
        let defaults = UserDefaults(suiteName: "AIRouterTests-\(UUID().uuidString)")!
        AIRouter(cloud: nil, defaults: defaults, onDeviceStatus: { .available }).allowsCloud = false
        let later = AIRouter(cloud: nil, defaults: defaults, onDeviceStatus: { .available })
        #expect(later.hasChosenCloud)
        #expect(!later.allowsCloud)
    }

    // MARK: Premium

    @Test func premiumLessonsGoToGemini() throws {
        let provider = try router(onDevice: .available, premium: true).provider(for: .answer(.student), inputLength: 100)
        #expect(provider.kind == .cloud)
    }

    @Test func premiumPlansPathsWithGemini() throws {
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

    @Test func premiumSendsLongInputToGemini() throws {
        let provider = try router(onDevice: .available, premium: true)
            .provider(for: .quiz, inputLength: OnDeviceProvider.inputBudget + 1)
        #expect(provider.kind == .cloud)
    }

    @Test func premiumWithoutAppleIntelligenceUsesGeminiWithoutSpending() throws {
        let router = self.router(onDevice: .deviceNotEligible, premium: true)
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
        let router = self.router(onDevice: .available)
        #expect(try router.provider(for: .answer(.student), inputLength: 100).kind == .onDevice)
        #expect(router.allowance.remaining == CloudAllowance.monthlyLimit)
    }

    @Test func freeLongInputStaysOnDevice() throws {
        let provider = try router(onDevice: .available)
            .provider(for: .followUp, inputLength: OnDeviceProvider.inputBudget * 3)
        #expect(provider.kind == .onDevice, "it trims history rather than spending cloud answers")
    }

    @Test func freeWithoutAppleIntelligenceSpendsTheAllowance() throws {
        let router = self.router(onDevice: .deviceNotEligible)
        #expect(try router.provider(for: .quiz, inputLength: 100).kind == .cloud)
        #expect(router.allowance.remaining == CloudAllowance.monthlyLimit - 1)
    }

    @Test func freeAllowanceUsedUpNeedsPremium() {
        #expect(throws: AIError.needsPremium) {
            try router(onDevice: .deviceNotEligible, freeLeft: 0).provider(for: .quiz, inputLength: 100)
        }
    }

    // MARK: Photos without text

    @Test func aPictureGoesToGeminiEvenWithAppleIntelligence() throws {
        let router = self.router(onDevice: .available)
        #expect(try router.provider(for: .answer(.quick), inputLength: 10, needsVision: true).kind == .cloud)
        #expect(router.allowance.remaining == CloudAllowance.monthlyLimit - 1, "free learners spend an answer")
    }

    @Test func aPictureNeedsCloudOn() {
        #expect(throws: AIError.imageNeedsCloud) {
            try router(onDevice: .available, allowsCloud: false).provider(for: .answer(.quick), inputLength: 10, needsVision: true)
        }
    }

    @Test func aPictureIsUnlimitedWithPremium() throws {
        let router = self.router(onDevice: .available, premium: true, freeLeft: 0)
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
        let router = self.router(onDevice: .deviceNotEligible)
        _ = try? router.pronunciationProvider()
        #expect(router.allowance.remaining == CloudAllowance.monthlyLimit)
    }

    @Test func pronunciationRespectsCloudBeingOff() {
        #expect(throws: AIError.unavailable) {
            try router(onDevice: .available, premium: true, allowsCloud: false).pronunciationProvider()
        }
    }

    // MARK: Nothing can take it

    @Test func failsWhenCloudIsOffOrMissing() {
        #expect(throws: AIError.unavailable) {
            try router(onDevice: .appleIntelligenceOff, allowsCloud: false).provider(for: .quiz, inputLength: 100)
        }
        #expect(throws: AIError.unavailable) {
            try router(onDevice: .deviceNotEligible, premium: true, cloudConfigured: false)
                .provider(for: .answer(.expert), inputLength: 100)
        }
    }

    @Test func aMinorNeverGetsCloudAI() {
        let router = self.router(onDevice: .unavailable, premium: true, age: .minor)
        #expect(!router.allowsCloud, "turned off for good")
        #expect(throws: AIError.adultsOnly) { try router.provider(for: .quiz, inputLength: 10) }
        #expect(throws: AIError.adultsOnly) { try router.provider(for: .quiz, inputLength: 10, needsVision: true) }
        #expect(throws: AIError.adultsOnly) { try router.pronunciationProvider() }
    }

    @Test func cloudAIWaitsForTheAgeCheck() {
        let router = self.router(onDevice: .unavailable, premium: true, age: nil)
        #expect(router.needsCloudConsent, "allowed before there was an age check")
        #expect(throws: AIError.unavailable) { try router.provider(for: .quiz, inputLength: 10) }

        router.confirmAge(.adult)
        #expect(!router.needsCloudConsent)
        #expect(throws: Never.self) { try router.provider(for: .quiz, inputLength: 10) }
    }

    @Test func onDeviceOnlyNeedsNoAgeCheck() {
        let router = self.router(onDevice: .available, allowsCloud: false, age: nil)
        #expect(!router.needsCloudConsent)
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

@Suite struct CloudAgeTests {
    private let calendar = Calendar(identifier: .gregorian)
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 11, day: 14))! }

    @Test func readsTheSharedAgeRange() {
        #expect(CloudAge(lowerBound: 18, upperBound: nil) == .adult)
        #expect(CloudAge(lowerBound: 13, upperBound: 17) == .minor)
        #expect(CloudAge(lowerBound: nil, upperBound: 17) == .minor)
        #expect(CloudAge(lowerBound: nil, upperBound: nil) == nil)
    }

    @Test func anAdultFromTheMonthTheyTurn18() {
        #expect(CloudAge(birthMonth: 11, birthYear: 2008, now: now, calendar: calendar) == .adult)
        #expect(CloudAge(birthMonth: 12, birthYear: 2008, now: now, calendar: calendar) == .minor)
        #expect(CloudAge(birthMonth: 1, birthYear: 1990, now: now, calendar: calendar) == .adult)
        #expect(CloudAge(birthMonth: 6, birthYear: 2012, now: now, calendar: calendar) == .minor)
    }
}
