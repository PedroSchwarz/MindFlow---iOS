import Foundation

/// How many learning actions (questions asked, quizzes finished, cards
/// reviewed) make a day.
nonisolated enum DailyGoal: String, CaseIterable, Identifiable, Sendable {
    case casual, regular, serious

    /// Easy to reach early on, so the first days are wins.
    static let initial = DailyGoal.casual
    static let storageKey = "dailyGoal"

    var id: String { rawValue }

    var actions: Int {
        switch self {
        case .casual: 5
        case .regular: 10
        case .serious: 20
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .casual: "Casual"
        case .regular: "Regular"
        case .serious: "Serious"
        }
    }

    var symbol: String {
        switch self {
        case .casual: "leaf"
        case .regular: "figure.walk"
        case .serious: "figure.run"
        }
    }
}

/// Streaks and daily activity from when things were learned.
nonisolated enum StudyStats {
    /// Local calendar days in a row with activity, ending today. A streak
    /// that ended yesterday still counts: today can keep it going.
    static func streakDays(_ activity: [Date], now: Date, calendar: Calendar = .current) -> Int {
        let days = Set(activity.map { calendar.startOfDay(for: $0) })
        var current = calendar.startOfDay(for: now)
        if !days.contains(current) {
            current = calendar.date(byAdding: .day, value: -1, to: current)!
        }
        var streak = 0
        while days.contains(current) {
            streak += 1
            current = calendar.date(byAdding: .day, value: -1, to: current)!
        }
        return streak
    }

    /// How many actions fell on each of the `days` local calendar days
    /// ending today, oldest first.
    static func actionsPerDay(_ activity: [Date], now: Date, days: Int = 7, calendar: Calendar = .current) -> [Int] {
        let today = calendar.startOfDay(for: now)
        var counts = Array(repeating: 0, count: days)
        for date in activity {
            let day = calendar.startOfDay(for: date)
            guard let offset = calendar.dateComponents([.day], from: day, to: today).day,
                  (0..<days).contains(offset)
            else { continue }
            counts[days - 1 - offset] += 1
        }
        return counts
    }
}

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
