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
        ]
        for prompt in prompts {
            #expect(prompt.hasSuffix(Prompts.safety))
        }
    }

    /// The full rules make the guardrails withhold harmless tips and starters.
    @Test func shortPromptsAreKeptSafeBriefly() {
        #expect(Prompts.pronunciation(.french, explainIn: "en").hasSuffix(Prompts.briefSafety))
        #expect(Prompts.starters(languageCode: "pt").hasSuffix(Prompts.briefSafety))
    }

    @Test func startersNameTheirLanguage() {
        #expect(Prompts.starters(languageCode: "pt").contains("Write them in Portuguese."))
    }

    @Test func safetyRulesOutSexualContent() {
        #expect(Prompts.safety.contains("Never write sexual or sexually suggestive content"))
    }

    @Test func requestsNameTheLanguageToExplainIn() {
        #expect(Prompts.request("Como funciona a vacina de RNA mensageiro?", explainIn: nil).hasSuffix("(Explain in Portuguese.)"))
        #expect(Prompts.request("Present simple vs present continuous", explainIn: "Spanish").hasSuffix("(Explain in Spanish.)"))
        #expect(Prompts.request("Why?", explainIn: nil) == "Why?", "too short to tell")
    }
}
