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

    @Test func rejectsAnOutOfRangeAnswer() {
        #expect(QuizQuestion(draft(correctIndex: 4)) == nil)
        #expect(QuizQuestion(draft(correctIndex: -1)) == nil)
    }

    @Test func rejectsDuplicateOrBlankOptions() {
        #expect(QuizQuestion(draft(options: ["A", "A", "B", "C"])) == nil)
        #expect(QuizQuestion(draft(options: ["A", " ", "B", "C"])) == nil)
    }

    @Test func validatedDropsBadQuestionsAndFailsWhenNoneAreLeft() throws {
        let mixed = QuizDraft(questions: [draft(), draft(correctIndex: 9)])
        #expect(try QuizQuestion.validated(mixed).count == 1)

        #expect(throws: AIError.invalidQuiz) {
            try QuizQuestion.validated(QuizDraft(questions: [draft(correctIndex: 9)]))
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
