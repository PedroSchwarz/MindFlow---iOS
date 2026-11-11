import Foundation
import Testing
@testable import MindFlow

@Suite struct AIRouterTests {
    private func router(
        onDevice: OnDeviceProvider.Status,
        cloudConfigured: Bool = true,
        allowsCloud: Bool
    ) -> AIRouter {
        let suite = "AIRouterTests-\(UUID().uuidString)"
        let router = AIRouter(
            cloud: cloudConfigured ? GeminiProvider(apiKey: "test", model: "test") : nil,
            defaults: UserDefaults(suiteName: suite)!,
            onDeviceStatus: { onDevice }
        )
        router.allowsCloud = allowsCloud
        return router
    }

    @Test func lessonsGoToGeminiWhenCloudIsAllowed() throws {
        let provider = try router(onDevice: .available, allowsCloud: true)
            .provider(for: .answer(.student), inputLength: 100)
        #expect(provider.kind == .cloud)
    }

    @Test func lessonsStayOnDeviceWhenCloudIsOff() throws {
        let provider = try router(onDevice: .available, allowsCloud: false)
            .provider(for: .answer(.student), inputLength: 100)
        #expect(provider.kind == .onDevice)
    }

    @Test(arguments: [AITask.quiz, .explain, .followUp, .answer(.quick)])
    func everythingElseStaysOnDevice(task: AITask) throws {
        let provider = try router(onDevice: .available, allowsCloud: true)
            .provider(for: task, inputLength: 100)
        #expect(provider.kind == .onDevice)
    }

    @Test func longInputGoesToGeminiWhenAllowed() throws {
        let provider = try router(onDevice: .available, allowsCloud: true)
            .provider(for: .quiz, inputLength: OnDeviceProvider.inputBudget + 1)
        #expect(provider.kind == .cloud)
    }

    @Test func longInputStaysOnDeviceWhenCloudIsOff() throws {
        let provider = try router(onDevice: .available, allowsCloud: false)
            .provider(for: .followUp, inputLength: OnDeviceProvider.inputBudget * 3)
        #expect(provider.kind == .onDevice, "it trims history rather than failing")
    }

    @Test func fallsBackToGeminiWithoutAppleIntelligence() throws {
        let provider = try router(onDevice: .deviceNotEligible, allowsCloud: true)
            .provider(for: .quiz, inputLength: 100)
        #expect(provider.kind == .cloud)
    }

    @Test func failsWhenNoModelCanTakeIt() {
        #expect(throws: AIError.unavailable) {
            try router(onDevice: .appleIntelligenceOff, allowsCloud: false)
                .provider(for: .quiz, inputLength: 100)
        }
        #expect(throws: AIError.unavailable) {
            try router(onDevice: .deviceNotEligible, cloudConfigured: false, allowsCloud: true)
                .provider(for: .answer(.expert), inputLength: 100)
        }
    }
}
