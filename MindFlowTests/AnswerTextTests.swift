import Testing
@testable import MindFlow

@Suite struct AnswerTextTests {
    @Test func turnsDelimitedLaTeXIntoPlainMath() {
        #expect(AnswerText.plainMath(#"\[ x = \frac{-b \pm \sqrt{b^2 - 4ac}}{2a} \]"#) == "x = (-b ± √(b² - 4ac))/(2a)")
        #expect(AnswerText.plainMath(#"Here, **\(x\)** is unknown and \( a \neq 0 \)."#) == "Here, **x** is unknown and a ≠ 0.")
        #expect(AnswerText.plainMath(#"$$\frac{3 \pm 1}{2} = 2$$"#) == "(3 ± 1)/2 = 2")
        #expect(AnswerText.plainMath(#"\( H_2O \) at \( 100^\circ C \)"#) == "H₂O at 100° C")
        #expect(AnswerText.plainMath(#"\( \text{speed} = \frac{d}{t} \)"#) == "speed = d/t")
    }

    @Test func leavesMathWithoutDelimitersAlone() {
        let code = #"In LaTeX, write `\frac{a}{b}` for a fraction. It costs $5 and $10."#
        #expect(AnswerText.plainMath(code) == code)
    }

    @Test func repairsPracticeLinks() {
        #expect(AnswerText.repairingSpeakLinks("[walk](walk:) and [I am walking](I am walking:)") == "[walk](speak:) and [I am walking](speak:)")
        #expect(AnswerText.repairingSpeakLinks("[Ich möchte einen Kaffee](speak: I want a coffee)") == "[Ich möchte einen Kaffee](speak:) (I want a coffee)")
        #expect(AnswerText.repairingSpeakLinks("[私は学生です] \n(speak: I am a student.)") == "[私は学生です](speak:) (I am a student.)")
        #expect(AnswerText.repairingSpeakLinks("[phrase](speak:present simple), presente simple. [Phrase](speak:Tsch%C3%BCss)") == "[present simple](speak:), presente simple. [Tschüss](speak:)")
        let fine = "[Hallo](speak:) [Tschüss](speak:Tsch%C3%BCss) [Apple](https://apple.com) [mail](mailto:a@b.c)"
        #expect(AnswerText.repairingSpeakLinks(fine) == fine)
    }

    @Test func linksBracketedPhrasesInThePracticedLanguage() {
        let answer = "[Ich möchte einen Kaffee mit Milch.] (I would like a coffee with milk.) Say [Nome] は [profissão]. [Hallo](speak:) stays."
        #expect(AnswerText.linkingBracketedPhrases(answer, in: .german)
            == "[Ich möchte einen Kaffee mit Milch.](speak:) (I would like a coffee with milk.) Say [Nome] は [profissão]. [Hallo](speak:) stays.")
    }
}
