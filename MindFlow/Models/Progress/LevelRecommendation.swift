import Foundation

/// The level to suggest for the next lesson, and why.
nonisolated struct LevelRecommendation: Equatable, Sendable {
    enum Change: Equatable, Sendable {
        /// Doing well: the next level up.
        case stepUp
        /// Struggling: the level below.
        case stepDown
        /// Neither: stay.
        case keep
        /// Quizzes say up, review cards say not yet: stay and review first.
        case reviewFirst
    }

    struct Quiz: Sendable {
        let level: LessonMode
        let correct: Int
        let total: Int
        let date: Date
    }

    struct Card: Sendable {
        let easeFactor: Double
        let repetitions: Int
    }

    /// How many of the latest quizzes at one level are weighed.
    static let window = 3
    static let levels: [LessonMode] = [.beginner, .student, .expert]

    let level: LessonMode
    let change: Change
    /// The level it's based on: the latest lesson quiz's.
    let basedOn: LessonMode
    /// Share right in the latest quizzes at `basedOn`, from 0 to 1.
    let accuracy: Double
    let quizCount: Int

    /// Looks at the latest `window` lesson quizzes at the latest quiz's
    /// level. It takes two of them to move, so one lucky or bad quiz
    /// doesn't. `nil` before the first lesson quiz.
    init?(quizzes: [Quiz], cards: [Card] = []) {
        let latestFirst = quizzes
            .filter { Self.levels.contains($0.level) }
            .sorted { $0.date > $1.date }
        guard let current = latestFirst.first?.level else { return nil }
        let recent = latestFirst.filter { $0.level == current }.prefix(Self.window)
        let questions = recent.reduce(0) { $0 + $1.total }
        let accuracy = questions == 0 ? 0 : Double(recent.reduce(0) { $0 + $1.correct }) / Double(questions)
        let enough = recent.count >= 2

        // A card whose ease dropped, or that was forgotten and started over,
        // is one the learner keeps losing.
        let slipping = cards.count { $0.easeFactor < 2 || $0.repetitions == 0 }
        let cardsSlipping = cards.count >= 5 && Double(slipping) / Double(cards.count) > 0.4

        let index = Self.levels.firstIndex(of: current)!
        switch accuracy {
        case _ where !enough: (level, change) = (current, .keep)
        case 0.85... where current == .expert: (level, change) = (current, .keep)
        case 0.85... where cardsSlipping: (level, change) = (current, .reviewFirst)
        case 0.85...: (level, change) = (Self.levels[index + 1], .stepUp)
        case ..<0.5 where current != .beginner: (level, change) = (Self.levels[index - 1], .stepDown)
        default: (level, change) = (current, .keep)
        }
        self.basedOn = current
        self.accuracy = accuracy
        self.quizCount = recent.count
    }
}
