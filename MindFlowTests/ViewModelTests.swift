import Foundation
import SwiftData
import Testing
@testable import MindFlow

/// An in-memory store for each test.
private func makeContext() throws -> ModelContext {
    let container = try ModelContainer(
        for: Schema(AppSchema.models),
        configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    )
    return ModelContext(container)
}

private func question(_ text: String, correct: Int = 0) -> QuizDraftQuestion {
    QuizDraftQuestion(question: text, options: ["A", "B", "C", "D"], correctIndex: correct, explanation: "Because.")
}

@Suite struct QuizViewModelTests {
    let context: ModelContext
    let conversation: Conversation
    let source = FakeProviderSource()

    init() throws {
        context = try makeContext()
        conversation = Conversation(title: "Why is the sky blue?", mode: .student)
        context.insert(conversation)
        let answer = Message(role: .model, text: "Rayleigh scattering.", source: .onDevice)
        context.insert(answer)
        answer.conversation = conversation
        source.provider.quizDraft = QuizDraft(questions: [question("One?"), question("Two?", correct: 2)])
    }

    @Test func loadsTheFirstQuestion() async {
        let model = QuizViewModel()
        await model.load(conversation: conversation, router: source)
        #expect(model.phase == .question(index: 0))
        #expect(model.questions.count == 2)
        #expect(model.source == .onDevice)
    }

    @Test func scoresAnswersAndFinishes() async throws {
        let model = QuizViewModel()
        await model.load(conversation: conversation, router: source)

        // Options are shuffled, so answer by each question's own index.
        let right = try #require(model.current).correctIndex
        let wrong = (right + 1) % 4
        model.select(right)
        model.select(wrong)
        #expect(model.selectedIndex == right, "the first pick sticks")
        model.next()
        let missed = (try #require(model.current).correctIndex + 1) % 4
        model.select(missed)
        model.next()

        #expect(model.phase == .finished)
        #expect(model.score == 1)
        #expect(model.answers == [right, missed])
        #expect(model.progress == 1)
    }

    @Test func finishedQuizBecomesCards() async {
        let model = QuizViewModel()
        await model.load(conversation: conversation, router: source)
        #expect(model.reviewCards(for: conversation).isEmpty, "no cards before the end")

        for _ in model.questions {
            model.select(0)
            model.next()
        }

        let cards = model.reviewCards(for: conversation)
        #expect(cards.map(\.front) == ["One?", "Two?"])
        #expect(cards.allSatisfy { $0.conversationID == conversation.id })
    }

    @Test func showsWhyNoQuizCouldBeMade() async {
        source.failure = .needsPremium
        let model = QuizViewModel()
        await model.load(conversation: conversation, router: source)
        #expect(model.phase == .failed(.needsPremium))
    }

    /// A lesson in a path learning German, which taught "Guten Tag".
    private func germanLesson() throws -> Conversation {
        let plan = try PathPlan(
            PathPlanDraft(
                title: "German",
                summary: "",
                steps: ["Hallo", "Zahlen", "Im Café"].map { PathPlanDraftStep(title: $0, objective: "Greet.") }
            ),
            goal: "I want to learn German"
        )
        let path = LearningPath.insert(
            goal: "I want to learn German", plan: plan, topic: nil, level: .beginner,
            practiceLanguage: .german, into: context
        )
        let lesson = Conversation(title: "Hallo", mode: .beginner)
        context.insert(lesson)
        lesson.pathStep = try #require(path.orderedSteps.first)
        let answer = Message(role: .model, text: "Say [Guten Tag](speak:) to greet.", source: .cloud)
        context.insert(answer)
        answer.conversation = lesson
        source.provider.quizDraft = QuizDraft(questions: [
            QuizDraftQuestion(
                question: "How do you greet someone?",
                options: ["Guten Tag", "Tschüss", "Danke", "Bitte"],
                correctIndex: 0,
                explanation: "It means good day."
            ),
            question("Two?"),
        ])
        return lesson
    }

    @Test func asksALanguageLessonForSpokenQuestions() async throws {
        let lesson = try germanLesson()
        let model = QuizViewModel()
        await model.load(conversation: lesson, router: source, canCheckSpeech: true)

        #expect(model.practiceLanguage == .german)
        #expect(model.questions.map(\.isSpoken) == [true, false], "a taught phrase is said even unmarked")
        let instructions = try #require(source.provider.lastInstructions)
        #expect(instructions.contains("spoken"))
    }

    @Test func noSpokenQuestionsWhenAnswersCantBeChecked() async throws {
        let lesson = try germanLesson()
        let model = QuizViewModel()
        await model.load(conversation: lesson, router: source, canCheckSpeech: false)

        #expect(model.practiceLanguage == nil)
        #expect(model.questions.allSatisfy { !$0.isSpoken })
    }

    @Test func scoresSpokenAnswersByHowTheyWereSaid() async throws {
        let model = QuizViewModel()
        await model.load(conversation: try germanLesson(), router: source, canCheckSpeech: true)

        model.answerSpoken(.close)
        #expect(model.score == 1, "close enough counts")
        model.next()
        model.answerSpoken(.good)
        #expect(model.selectedIndex == nil, "not a spoken question")
    }

    @Test func aMissedSpokenAnswerPicksNoOption() async throws {
        let model = QuizViewModel()
        await model.load(conversation: try germanLesson(), router: source, canCheckSpeech: true)

        model.answerSpoken(.tryAgain)
        #expect(model.score == 0)
        #expect(model.answers.first == QuizQuestion.missedSpoken)
    }

    @Test func cantSpeakTurnsTheRestIntoMultipleChoice() async throws {
        let model = QuizViewModel()
        await model.load(conversation: try germanLesson(), router: source, canCheckSpeech: true)

        model.cantSpeak()
        #expect(model.questions.allSatisfy { !$0.isSpoken })
        let right = try #require(model.current).correctIndex
        model.select(right)
        #expect(model.score == 1)
    }

    @Test func rejectsAQuizWithNoUsableQuestions() async {
        source.provider.quizDraft = QuizDraft(questions: [])
        let model = QuizViewModel()
        await model.load(conversation: conversation, router: source)
        #expect(model.phase == .failed(.invalidQuiz))
    }
}

@Suite struct NewPathModelTests {
    let context: ModelContext
    let source = FakeProviderSource()

    init() throws {
        context = try makeContext()
        source.provider.planDraft = PathPlanDraft(
            title: "Investing basics",
            summary: "Where money goes.",
            steps: ["Stocks", "Bonds", "Funds"].map { PathPlanDraftStep(title: $0, objective: "Explain \($0).") }
        )
    }

    @Test func blankGoalCantBeCreated() async {
        let model = NewPathModel()
        model.goal = "   "
        #expect(!model.canCreate)
        #expect(await model.create(using: source, in: context) == nil)
        #expect(source.requests.isEmpty, "no model is asked")
    }

    @Test func plansAndStoresThePath() async throws {
        let model = NewPathModel()
        model.goal = "  Learn to invest  "
        model.level = .beginner

        let path = try #require(await model.create(using: source, in: context))

        #expect(path.goal == "Learn to invest")
        #expect(path.level == .beginner)
        #expect(path.orderedSteps.map(\.title) == ["Stocks", "Bonds", "Funds"])
        #expect(!model.isPlanning)
        #expect(model.error == nil)
        #expect(try context.fetchCount(FetchDescriptor<LearningPath>()) == 1)
    }

    @Test func turnsOnSpeakingPracticeForALanguageGoal() async throws {
        let model = NewPathModel()
        model.goal = "I want to learn German for an Europe trip next year"

        let path = try #require(await model.create(using: source, in: context))

        #expect(path.practiceLanguage == .german, "even when the planner leaves it out")
        #expect(source.provider.lastInstructions?.contains("wants to speak Deutsch") == true)
    }

    @Test func reportsAPlanTooShortToUse() async throws {
        source.provider.planDraft = PathPlanDraft(title: "Thin", summary: "", steps: [])
        let model = NewPathModel()
        model.goal = "Learn to invest"

        #expect(await model.create(using: source, in: context) == nil)
        #expect(model.error == .invalidPlan)
        #expect(try context.fetchCount(FetchDescriptor<LearningPath>()) == 0)
    }

    @Test func reportsWhenNoModelCanPlan() async {
        source.failure = .unavailable
        let model = NewPathModel()
        model.goal = "Learn to invest"

        #expect(await model.create(using: source, in: context) == nil)
        #expect(model.error == .unavailable)
        #expect(model.canCreate, "it can be tried again")
    }

    @Test func otherErrorsReadAsNetworkErrors() async {
        source.provider.failure = URLError(.notConnectedToInternet)
        let model = NewPathModel()
        model.goal = "Learn to invest"

        _ = await model.create(using: source, in: context)
        guard case .network = model.error else {
            Issue.record("Expected a network error, got \(String(describing: model.error))")
            return
        }
    }
}

@Suite struct LessonViewModelTests {
    let context: ModelContext
    let conversation: Conversation
    let source = FakeProviderSource()

    init() throws {
        context = try makeContext()
        conversation = Conversation(title: "Why is the sky blue?", mode: .quick)
        context.insert(conversation)
    }

    @Test func storesTheFinishedAnswer() async {
        let model = LessonViewModel(conversation: conversation)
        model.send("Why is the sky blue?", router: source, context: context)
        await model.waitForAnswer()

        let messages = conversation.orderedMessages
        #expect(messages.map(\.role) == [.user, .model])
        #expect(messages.last?.text == "A short answer.")
        #expect(messages.last?.source == .onDevice)
        #expect(model.streamingText == nil)
        #expect(!model.isGenerating)
        #expect(model.canQuiz)
    }

    @Test func blankQuestionsAreIgnored() {
        let model = LessonViewModel(conversation: conversation)
        model.send("  ", router: source, context: context)
        #expect(conversation.orderedMessages.isEmpty)
        #expect(source.requests.isEmpty)
    }

    @Test func keepsTheQuestionWhenNoModelCanAnswer() async {
        source.failure = .needsPremium
        let model = LessonViewModel(conversation: conversation)
        model.send("Why is the sky blue?", router: source, context: context)
        await model.waitForAnswer()

        #expect(model.error == .needsPremium)
        #expect(conversation.pendingQuestion?.text == "Why is the sky blue?", "it can be answered later")
    }

    @Test func namesAnUntitledLessonAfterItsAnswer() async {
        conversation.isUntitled = true
        source.provider.answerSnapshots = ["# Light and the sky\n\nBlue light scatters most."]
        let model = LessonViewModel(conversation: conversation)
        model.send("What's in this photo?", router: source, context: context)
        await model.waitForAnswer()

        #expect(conversation.title == "Light and the sky")
        #expect(!conversation.isUntitled)
    }

    @Test func stopsAnAnswerThatLoops() async throws {
        let intro = "# Greetings\n\nHere are some greetings to practice.\n\n"
        let loop = "- [Guten Morgen](speak:) means good morning.\n"
        source.provider.answerSnapshots = (1...200).map { intro + String(repeating: loop, count: $0) }
        source.provider.neverFinishes = true
        let model = LessonViewModel(conversation: conversation)
        model.send("How do I say hello?", router: source, context: context)
        await model.waitForAnswer()

        let answer = try #require(conversation.orderedMessages.last)
        #expect(answer.role == .model)
        #expect(answer.text == intro + loop.trimmingCharacters(in: .newlines))
        #expect(!model.isGenerating)
    }

    @Test func asksForAPathLessonRatherThanSendingItsTitle() async throws {
        let plan = try PathPlan(
            PathPlanDraft(
                title: "German for travel",
                summary: "",
                steps: ["Hallo sagen", "Zahlen", "Im Café"].map { PathPlanDraftStep(title: $0, objective: "Greet someone.") }
            ),
            goal: "I want to learn German for a trip next year"
        )
        let path = LearningPath.insert(
            goal: "I want to learn German for a trip next year", plan: plan, topic: nil, level: .beginner,
            practiceLanguage: .german, into: context
        )
        let step = try #require(path.orderedSteps.first)
        let lesson = Conversation(title: step.title, mode: .beginner)
        context.insert(lesson)
        lesson.pathStep = step

        let model = LessonViewModel(conversation: lesson)
        model.send(step.title, router: source, context: context)
        await model.waitForAnswer()

        let prompt = try #require(source.provider.lastPrompt)
        #expect(prompt.contains("Teach me the next lesson in my learning path, \"Hallo sagen\""))
        #expect(prompt.contains("Greet someone."))
        #expect(source.provider.lastInstructions?.contains("Write in English") == true)
        #expect(lesson.orderedMessages.first?.text == "Hallo sagen", "the page still shows the title")
    }
}
