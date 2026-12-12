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

    @Test func tipsArePlainText() {
        let feedback = PronunciationFeedback(heard: "", rating: .close, tips: [
            "**Kaffee**: say `Kah-feh`. en-US",
            "**Kaffee**: say `Kah-feh`.",
            "Stress *hät*-te (en-US)",
        ]).cleaned
        #expect(feedback.tips == ["Kaffee: say Kah-feh.", "Stress hät-te"])
    }
}

@Suite struct PronunciationCheckTests {
    @Test func theSamePhraseIsGood() {
        #expect(PronunciationCheck.rating(heard: "guten morgen, wie geht's", target: "Guten Morgen, wie geht's?", in: .german) == .good)
    }

    @Test func oneWordOffIsClose() {
        #expect(PronunciationCheck.rating(heard: "guten morgan wie geht's", target: "Guten Morgen, wie geht's?", in: .german) == .close)
    }

    @Test func aDifferentPhraseIsTryAgain() {
        #expect(PronunciationCheck.rating(heard: "good morning", target: "Guten Morgen, wie geht's?", in: .german) == .tryAgain)
        #expect(PronunciationCheck.rating(heard: "", target: "Hola", in: .spanish) == .tryAgain)
    }

    @Test func accentsCount() {
        #expect(PronunciationCheck.rating(heard: "tu es la", target: "Tu es là", in: .french) == .close)
    }

    @Test func extraWordsCountAgainstIt() {
        #expect(PronunciationCheck.rating(heard: "hola hola hola amigo", target: "Hola amigo", in: .spanish) == .tryAgain)
    }

    @Test func findsTheWordsThatDidntComeThrough() {
        #expect(PronunciationCheck.missedWords(heard: "Ich hatte gern einen Kaffee", target: "Ich hätte gern einen Kaffee", in: .german) == ["hätte"])
        #expect(PronunciationCheck.missedWords(heard: "Sie", target: "Können Sie mir bitte helfen", in: .german) == ["Können", "mir", "bitte", "helfen"])
        #expect(PronunciationCheck.missedWords(heard: "Donde esta la estacion", target: "¿Dónde está la estación?", in: .spanish) == ["Dónde", "está", "estación"])
        #expect(PronunciationCheck.missedWords(heard: "ありがとございます", target: "ありがとうございます", in: .japanese) == ["う"])
        #expect(PronunciationCheck.missedWords(heard: "hola hola amigo", target: "Hola amigo", in: .spanish).isEmpty)
    }

    @Test func comparesCharactersWithoutSpaces() {
        #expect(PronunciationCheck.rating(heard: "おはようございます", target: "おはようございます。", in: .japanese) == .good)
        #expect(PronunciationCheck.rating(heard: "おはようござえます", target: "おはようございます", in: .japanese) == .close)
        #expect(PronunciationCheck.rating(heard: "こんにちは", target: "おはようございます", in: .japanese) == .tryAgain)
    }
}
