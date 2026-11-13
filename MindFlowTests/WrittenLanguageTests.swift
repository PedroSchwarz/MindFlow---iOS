import Foundation
import Testing
@testable import MindFlow

struct WrittenLanguageTests {
    @Test(arguments: [
        ("I want to learn German", "English"),
        ("I want to learn German for an Europe trip next year", "English"),
        ("Quero aprender alemão para viajar", "Portuguese"),
        ("Quiero aprender a hablar japonés", "Spanish"),
    ])
    func namesTheLanguageAGoalIsWrittenIn(goal: String, language: String) {
        #expect(WrittenLanguage.name(of: goal, fallback: Locale(identifier: "fr")) == language)
    }

    @Test func fallsBackWhenItCantTell() {
        #expect(WrittenLanguage.name(of: "", fallback: Locale(identifier: "pt-BR")) == "Portuguese")
    }

    @Test func pathPromptsExplainInTheGoalsLanguage() {
        let lesson = Prompts.answer(.beginner, practicing: .german, explainIn: "English", on: .onDevice)
        #expect(lesson.contains("Explain in English"))
        #expect(lesson.contains("Write in English"))
        #expect(!lesson.contains("Answer in the language of the question"))

        let plan = Prompts.plan(level: .beginner, topic: nil, practicing: .german, writtenIn: "English")
        #expect(plan.contains("step titles and objectives in English"))

        #expect(Prompts.quiz(.beginner, explainIn: "English").contains("explanations in English"))
    }

    @Test func otherLessonsFollowTheQuestion() {
        #expect(Prompts.answer(.student, on: .cloud).contains("Answer in the language of the question"))
    }
}
