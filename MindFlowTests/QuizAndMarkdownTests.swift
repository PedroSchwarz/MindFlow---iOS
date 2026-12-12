import Testing
@testable import MindFlow

@Suite struct QuizQuestionTests {
    private func draft(
        options: [String] = ["A", "B", "C", "D"],
        correctIndex: Int = 2
    ) -> QuizDraftQuestion {
        QuizDraftQuestion(question: "Q?", options: options, correctIndex: correctIndex, explanation: "Because.")
    }

    @Test func shufflingKeepsTheCorrectAnswer() throws {
        for _ in 0..<20 {
            let question = try #require(QuizQuestion(draft()))
            #expect(question.options[question.correctIndex] == "C")
            #expect(Set(question.options) == ["A", "B", "C", "D"])
        }
    }

    @Test func rejectsABlankAnswer() {
        let blank = QuizDraftQuestion(question: "Q?", answer: " ", wrongAnswers: ["A", "B", "C"], explanation: "Because.")
        #expect(QuizQuestion(blank) == nil)
    }

    @Test func theWrittenAnswerIsTheCorrectOne() throws {
        let draft = QuizDraftQuestion(question: "Capital?", answer: "Canberra", wrongAnswers: ["Sydney", "Melbourne", "Hobart"], explanation: "Canberra.")
        #expect(try #require(QuizQuestion(draft)).correctAnswer == "Canberra")
    }

    @Test func dropsRepeatedAndBlankOptions() throws {
        let repeated = try #require(QuizQuestion(draft(options: ["A", "a", "B", "C"])))
        #expect(Set(repeated.options) == ["A", "B", "C"])
        let blank = try #require(QuizQuestion(draft(options: ["A", " ", "B", "C"])))
        #expect(Set(blank.options) == ["A", "B", "C"])
    }

    @Test func needsThreeDistinctOptions() {
        let bill = QuizDraftQuestion(
            question: "How do you ask for the bill?",
            answer: "Die Rechnung, bitte",
            wrongAnswers: ["Die Rechnung, bitte", "Die Rechnung, bitte", "Danke"],
            explanation: "That's how."
        )
        #expect(QuizQuestion(bill) == nil)
    }

    @Test func dropsMarkdownTheModelCopiedFromTheLesson() throws {
        let question = try #require(QuizQuestion(QuizDraftQuestion(
            question: "How does a **CartProvider** use a *custom singleton*?",
            options: ["**One**", "Two", "Three", "Four"],
            correctIndex: 0,
            explanation: "Because `notifyListeners()` runs."
        )))
        #expect(question.question == "How does a CartProvider use a custom singleton?")
        #expect(question.correctAnswer == "One")
        #expect(question.explanation == "Because notifyListeners() runs.")
    }

    @Test func dropsLettersBeforeOptionsThatShufflingWouldMismatch() throws {
        let question = try #require(QuizQuestion(draft(options: ["A) One", "B) Two", "C) Three", "D. Four"])))
        #expect(Set(question.options) == ["One", "Two", "Three", "Four"])
        #expect(question.correctAnswer == "Three")
    }

    @Test func keepsAnOptionThatOnlyLooksLettered() throws {
        let question = try #require(QuizQuestion(draft(options: ["A. Lincoln", "Grant", "Lee", "Davis"])))
        #expect(question.options.contains("A. Lincoln"))
    }

    private func spoken(_ answer: String, marked: Bool? = nil) -> QuizDraftQuestion {
        QuizDraftQuestion(
            question: "How do you say it?",
            options: [answer, "Tschüss", "Danke", "Bitte"].map { $0 == answer ? $0 : "\($0) \(answer.count)" },
            correctIndex: 0,
            explanation: "[\(answer)](speak:) is how.",
            spoken: marked
        )
    }

    @Test func noSpokenQuestionsOutsideALanguageLesson() throws {
        let questions = try QuizQuestion.validated(QuizDraft(questions: [spoken("Hallo", marked: true)]))
        #expect(questions.allSatisfy { !$0.isSpoken })
        #expect(questions[0].explanation == "Hallo is how.", "no links left to tap")
    }

    @Test func keepsTwoSpokenQuestionsTheModelMarked() throws {
        let draft = QuizDraft(questions: [
            spoken("Hallo", marked: true), spoken("Guten Tag", marked: true),
            spoken("Danke schön", marked: true), draft(),
        ])
        let questions = try QuizQuestion.validated(draft, phrases: [])
        #expect(questions.map(\.isSpoken) == [true, true, false, false])
    }

    @Test func makesQuestionsOnTaughtPhrasesSpokenWhenTheModelMarkedTooFew() throws {
        let draft = QuizDraft(questions: [
            draft(), spoken("Guten Morgen"), spoken("Wie geht's"), spoken("Auf Wiedersehen"),
        ])
        let questions = try QuizQuestion.validated(draft, phrases: ["guten morgen!", "Auf Wiedersehen"])
        #expect(questions.map(\.isSpoken) == [false, true, false, true])
        #expect(questions[1].correctAnswer == "Guten Morgen")
    }

    @Test func validatedDropsBadQuestionsAndFailsWhenNoneAreLeft() throws {
        let bad = draft(options: ["A", "A", "A", "B"], correctIndex: 0)
        let mixed = QuizDraft(questions: [draft(), bad])
        #expect(try QuizQuestion.validated(mixed).count == 1)

        #expect(throws: AIError.invalidQuiz) {
            try QuizQuestion.validated(QuizDraft(questions: [bad]))
        }
    }
}

@Suite struct MarkdownBlockTests {
    @Test func parsesTheBlocksModelsWrite() {
        let blocks = MarkdownBlock.parse("""
        ## Title
        First line
        second line

        - one
        - two
        1. first
        2. second
        > quoted
        """)
        #expect(blocks == [
            .heading(level: 2, "Title"),
            .paragraph("First line\nsecond line"),
            .bullets(["one", "two"]),
            .numbered(["first", "second"]),
            .quote("quoted"),
        ])
    }

    @Test func keepsCodeAsIsAndRendersAnUnfinishedBlockWhileStreaming() {
        #expect(MarkdownBlock.parse("```\nlet x = 1\n- not a list\n```") == [.code("let x = 1\n- not a list")])
        #expect(MarkdownBlock.parse("Intro\n```swift\nlet x") == [.paragraph("Intro"), .code("let x")])
    }

    @Test func trimsPaddedListMarkers() {
        #expect(MarkdownBlock.parse("*   [Ciao](speak:) – hi\n2.  Two") == [
            .bullets(["[Ciao](speak:) – hi"]),
            .numbered(["Two"]),
        ])
    }

    @Test func hashWithoutASpaceIsNotAHeading() {
        #expect(MarkdownBlock.parse("#hashtag") == [.paragraph("#hashtag")])
    }

    @Test func parsesATableWithAHeader() {
        let text = """
        Practice:
        | Phrase | Meaning |
        | :--- | :---: |
        | [Hallo](speak:) | Hello |
        | [Guten Tag](speak:) | Good day |

        Now try them.
        """
        #expect(MarkdownBlock.parse(text) == [
            .paragraph("Practice:"),
            .table(header: ["Phrase", "Meaning"], rows: [
                ["[Hallo](speak:)", "Hello"],
                ["[Guten Tag](speak:)", "Good day"],
            ]),
            .paragraph("Now try them."),
        ])
    }

    @Test func padsShortRowsAndKeepsEscapedPipes() {
        #expect(MarkdownBlock.parse("| a | b \\| c |\n| d |") == [
            .table(header: [], rows: [["a", "b | c"], ["d", ""]]),
        ])
    }

    @Test func rendersAHalfStreamedRow() {
        #expect(MarkdownBlock.parse("| A | B |\n|---|---|\n| Ich") == [
            .table(header: ["A", "B"], rows: [["Ich", ""]]),
        ])
    }
}
