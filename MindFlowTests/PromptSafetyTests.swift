import Testing
@testable import MindFlow

/// Learners can be any age, so every prompt has to carry the safety rules.
@Suite struct PromptSafetyTests {
    @Test(arguments: LessonMode.allCases, [AIProviderKind.onDevice, .cloud])
    func answersAreKeptSafe(mode: LessonMode, provider: AIProviderKind) {
        #expect(Prompts.answer(mode, practicing: .german, on: provider).hasSuffix(Prompts.safety))
    }

    @Test func everyOtherPromptIsKeptSafe() {
        let prompts = [
            Prompts.plan(level: .beginner, topic: nil, writtenIn: "English"),
            Prompts.quiz(.student, practicing: .spanish),
            Prompts.starters(languageCode: "en"),
            Prompts.pronunciation(.french, explainIn: "en"),
        ]
        for prompt in prompts {
            #expect(prompt.hasSuffix(Prompts.safety))
        }
    }

    @Test func safetyRulesOutSexualContent() {
        #expect(Prompts.safety.contains("Never write sexual or sexually suggestive content"))
    }
}
