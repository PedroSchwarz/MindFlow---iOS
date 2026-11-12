import Foundation
import Testing
@testable import MindFlow

@Suite struct SpeakLinksTests {
    @Test func stripsLinksToTheirPhrases() {
        let text = "Say [Guten Morgen](speak:) (good morning) and [Tschüss!](speak:x)."
        #expect(SpeakLinks.stripped(text) == "Say Guten Morgen (good morning) and Tschüss!.")
    }

    @Test func leavesOtherLinksAlone() {
        let text = "See [Apple](https://apple.com) and [brackets] (speak:)."
        #expect(SpeakLinks.stripped(text) == text)
        #expect(SpeakLinks.addressed(text) == text)
    }

    @Test func addressedLinksCarryTheirPhraseBack() throws {
        let addressed = SpeakLinks.addressed("[¿Qué tal? (informal)](speak:)")
        let attributed = try AttributedString(markdown: addressed)
        let url = try #require(attributed.runs.compactMap(\.link).first)
        #expect(url.scheme == "speak")
        #expect(SpeakLinks.phrase(in: url) == "¿Qué tal? (informal)")
    }

    @Test func otherSchemesAreNotPhrases() {
        #expect(SpeakLinks.phrase(in: URL(string: "https://apple.com")!) == nil)
    }
}

@Suite struct PracticeLanguageTests {
    @Test(arguments: [("de-DE", PracticeLanguage.german), ("de", .german), ("de_AT", .german), ("PT", .portuguese), (" ja-JP ", .japanese)])
    func findsTheLanguage(tag: String, expected: PracticeLanguage) {
        #expect(PracticeLanguage(tag: tag) == expected)
    }

    @Test(arguments: [nil, "", "xx-YY", "klingon"])
    func unknownTagsAreNil(tag: String?) {
        #expect(PracticeLanguage(tag: tag) == nil)
    }

    @Test func planPicksUpTheLanguage() throws {
        let steps = ["A", "B", "C"].map { PathPlanDraftStep(title: $0, objective: "") }
        let speaking = try PathPlan(PathPlanDraft(title: "German", summary: "", steps: steps, practiceLanguage: "de"), goal: "Speak German")
        #expect(speaking.practiceLanguage == .german)
        let other = try PathPlan(PathPlanDraft(title: "History", summary: "", steps: steps, practiceLanguage: nil), goal: "History")
        #expect(other.practiceLanguage == nil)
    }
}

@Suite struct PronunciationFeedbackTests {
    @Test func cleansUpTheModelsAnswer() {
        let feedback = PronunciationFeedback(heard: "  gutten morgen ", rating: .close, tips: [" a ", "", "b", "c", "d"]).cleaned
        #expect(feedback.heard == "gutten morgen")
        #expect(feedback.tips == ["a", "b", "c"])
    }

    @Test func decodesGeminisJSON() throws {
        let json = #"{"heard":"hola","rating":"tryAgain","tips":["Roll the r"]}"#
        let feedback = try JSONDecoder().decode(PronunciationFeedback.self, from: Data(json.utf8))
        #expect(feedback.rating == .tryAgain)
    }
}
