import Foundation
import SwiftData
import Testing
@testable import MindFlow

@Suite struct PathPlanTests {
    private func draft(_ titles: [String], title: String = "Investing") -> PathPlanDraft {
        PathPlanDraft(
            title: title,
            summary: " Where money goes. ",
            steps: titles.map { PathPlanDraftStep(title: $0, objective: "Do \($0)") }
        )
    }

    @Test func trimsAndKeepsUsableSteps() throws {
        let plan = try PathPlan(draft([" Stocks ", "", "Bonds", "Funds"]), goal: "Invest")
        #expect(plan.steps.map(\.title) == ["Stocks", "Bonds", "Funds"])
        #expect(plan.summary == "Where money goes.")
    }

    @Test func capsTheSteps() throws {
        let plan = try PathPlan(draft((1...10).map { "Step \($0)" }), goal: "Invest")
        #expect(plan.steps.count == PathPlan.maxSteps)
    }

    @Test func tooFewStepsIsInvalid() {
        #expect(throws: AIError.invalidPlan) {
            try PathPlan(draft(["Stocks", " "]), goal: "Invest")
        }
    }

    @Test func fallsBackToTheGoalForATitle() throws {
        let plan = try PathPlan(draft(["A", "B", "C"], title: "  "), goal: " Learn to invest ")
        #expect(plan.title == "Learn to invest")
    }

    @Test func longTitlesLoseTheirSubtitle() throws {
        let plan = try PathPlan(
            draft([
                "Integration Techniques: Substitution and Partial Fractions",
                "Numerical Differentiation and Symbolic Integration",
                "Differential Equations in Physical Systems",
                "Limits: The Idea",
                "Series",
            ]),
            goal: "calculus"
        )
        #expect(plan.steps.map(\.title) == [
            "Integration Techniques", "Numerical Differentiation", "Differential Equations", "Limits: The Idea", "Series",
        ])
    }

    @Test func theGoalsOwnLanguageIsNotOneToPractice() throws {
        let steps = ["A", "B", "C"].map { PathPlanDraftStep(title: $0, objective: "") }
        let guitar = try PathPlan(
            PathPlanDraft(title: "Violão", summary: "", steps: steps, practiceLanguage: "pt-BR"),
            goal: "Aprender a tocar violão do zero"
        )
        #expect(guitar.practiceLanguage == nil)
        let munich = try PathPlan(
            PathPlanDraft(title: "Munich", summary: "", steps: steps, practiceLanguage: "de-DE"),
            goal: "I'm moving to Munich and want to chat with my neighbors"
        )
        #expect(munich.practiceLanguage == .german)
    }
}

@MainActor
@Suite struct LearningPathTests {
    let container: ModelContainer
    let context: ModelContext
    let path: LearningPath

    init() throws {
        container = try ModelContainer(
            for: Schema(AppSchema.models),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        context = container.mainContext
        let plan = try PathPlan(
            PathPlanDraft(
                title: "Investing",
                summary: "Basics",
                steps: ["Stocks", "Bonds", "Funds"].map { PathPlanDraftStep(title: $0, objective: "Explain \($0).") }
            ),
            goal: "Learn to invest"
        )
        path = LearningPath.insert(goal: "Learn to invest", plan: plan, topic: nil, level: .beginner, into: context)
    }

    private var steps: [PathStep] { path.orderedSteps }

    @Test func onlyTheFirstStepStartsUnlocked() {
        #expect(steps.map(\.title) == ["Stocks", "Bonds", "Funds"])
        #expect(steps.map { path.status(of: $0) } == [.available, .locked, .locked])
        #expect(path.currentStep === steps[0])
    }

    @Test func passingAQuizUnlocksTheNextStep() throws {
        let outcome = try #require(steps[0].recordQuiz(correct: 4, of: 5))
        #expect(outcome == PathStepOutcome(passed: true, nextStep: "Bonds", isPathComplete: false))
        #expect(steps.map { path.status(of: $0) } == [.passed, .available, .locked])
        #expect(path.passedCount == 1)
    }

    @Test func aLowScoreDoesntPassButKeepsTheBest() throws {
        let outcome = try #require(steps[0].recordQuiz(correct: 3, of: 5))
        #expect(!outcome.passed)
        #expect(outcome.nextStep == nil)
        #expect(steps[0].bestScore == 0.6)
        _ = steps[0].recordQuiz(correct: 1, of: 5)
        #expect(steps[0].bestScore == 0.6)
    }

    @Test func aPassedStepStaysPassed() {
        _ = steps[0].recordQuiz(correct: 5, of: 5)
        let outcome = steps[0].recordQuiz(correct: 0, of: 5)
        #expect(outcome?.passed == true)
        #expect(steps[0].bestScore == 1)
    }

    @Test func passingEveryStepCompletesThePath() {
        _ = steps[0].recordQuiz(correct: 5, of: 5)
        _ = steps[1].recordQuiz(correct: 5, of: 5)
        let outcome = steps[2].recordQuiz(correct: 4, of: 5)
        #expect(outcome == PathStepOutcome(passed: true, nextStep: nil, isPathComplete: true))
        #expect(path.isComplete)
        #expect(path.currentStep == nil)
    }

    @Test func curriculumPlacesTheStep() throws {
        let first = try #require(steps[0].curriculum)
        #expect(first.contains("step 1 of 3"))
        #expect(first.contains("It is the first step."))
        let second = try #require(steps[1].curriculum)
        #expect(second.contains("Earlier steps covered: Stocks."))
        #expect(second.contains("Explain Bonds."))
    }

    @Test func deletingTheLessonKeepsTheStepPassed() throws {
        let conversation = Conversation(title: "Stocks", mode: .beginner)
        context.insert(conversation)
        conversation.pathStep = steps[0]
        _ = steps[0].recordQuiz(correct: 5, of: 5)
        try context.save()

        context.delete(conversation)
        try context.save()

        #expect(steps[0].conversation == nil)
        #expect(steps[0].isPassed)
    }

    @Test func deletingThePathDeletesItsLessonsButKeepsTheirCards() throws {
        let lesson = Conversation(title: "Stocks", mode: .beginner)
        context.insert(lesson)
        lesson.pathStep = steps[0]
        let message = Message(role: .user, text: "Stocks")
        context.insert(message)
        message.conversation = lesson
        let other = Conversation(title: "Why is the sky blue?", mode: .quick)
        context.insert(other)
        context.insert(ReviewCard(front: "A share is…", back: "Part of a company", schedule: CardSchedule(easeFactor: 2.5, intervalDays: 0, repetitions: 0, dueAt: .now), conversationID: lesson.id))
        try context.save()

        path.delete(from: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<LearningPath>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<PathStep>()) == 0)
        #expect(try context.fetch(FetchDescriptor<Conversation>()).map(\.title) == ["Why is the sky blue?"])
        #expect(try context.fetchCount(FetchDescriptor<Message>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<ReviewCard>()) == 1, "what was learned stays")
    }
}
