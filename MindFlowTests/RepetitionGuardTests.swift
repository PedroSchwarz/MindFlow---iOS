import Foundation
import Testing
@testable import MindFlow

struct RepetitionGuardTests {
    @Test func leavesANormalAnswerAlone() {
        let answer = """
        # Greetings

        - [Hallo](speak:) means hello.
        - [Guten Morgen](speak:) means good morning.
        - [Tschüss](speak:) means bye.

        Germans say *Guten Tag* in shops. Which one would you use at 9 a.m.?
        """
        #expect(RepetitionGuard.trimmed(answer) == nil)
    }

    @Test func leavesShortRepetitionAlone() {
        let answer = String(repeating: "[Danke](speak:) ", count: 4)
        #expect(RepetitionGuard.trimmed(answer) == nil)
    }

    @Test func keepsTheFirstCopyOfARepeatedLine() {
        let intro = "Practice these:\n"
        let line = "- [Wie geht es dir?](speak:) How are you?\n"
        let looped = intro + String(repeating: line, count: 40)
        #expect(RepetitionGuard.trimmed(looped) == intro + "- [Wie geht es dir?](speak:) How are you?")
    }

    @Test func catchesALoopWithinOneLine() {
        let looped = "Say it slowly: " + String(repeating: "Entschuldigung, ", count: 60)
        #expect(RepetitionGuard.trimmed(looped) == "Say it slowly: Entschuldigung,")
    }

    @Test func catchesAListThatKeepsCounting() {
        let looped = "Numbers:\n" + (10...70).map { "\($0). [Eins](speak:) is one\n" }.joined()
        let trimmed = RepetitionGuard.trimmed(looped)
        #expect(trimmed == "Numbers:\n10. [Eins](speak:) is one")
    }

    @Test func catchesARepeatedParagraphBlock() throws {
        let block = """
        ## Ordering coffee

        Say [Einen Kaffee, bitte](speak:) to order. The waiter may ask [Mit Milch?](speak:).


        """
        let looped = "# Café German\n\n" + String(repeating: block, count: 8)
        let trimmed = try #require(RepetitionGuard.trimmed(looped))
        #expect(trimmed == "# Café German\n\n" + block.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    @Test func cutsOnAWholeCharacter() {
        let looped = String(repeating: "Größe ü ", count: 100)
        let trimmed = RepetitionGuard.trimmed(looped)
        #expect(trimmed == "Größe ü")
    }
}
