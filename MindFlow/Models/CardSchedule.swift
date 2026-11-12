import Foundation

/// How well a card was remembered, from forgotten to effortless.
nonisolated enum ReviewGrade: String, CaseIterable, Sendable {
    case again, hard, good, easy

    /// SM-2's quality score: 0-5, with 3 and up a successful recall.
    var quality: Int {
        switch self {
        case .again: 1
        case .hard: 3
        case .good: 4
        case .easy: 5
        }
    }
}

/// When a card comes back, using SM-2: every good recall spreads the reviews
/// further apart, a lapse starts them over.
nonisolated struct CardSchedule: Equatable, Sendable {
    /// How fast the interval grows; easier cards grow faster.
    var easeFactor: Double
    /// Days until the next review; `0` while the card is being learned.
    var intervalDays: Int
    /// Good recalls in a row.
    var repetitions: Int
    var dueAt: Date

    static let defaultEase = 2.5
    static let minimumEase = 1.3
    /// Coming back this soon after a lapse.
    static let relearnDelay: TimeInterval = 10 * 60
    /// Remembered for three weeks or more.
    static let masteredIntervalDays = 21

    /// A card nobody has reviewed yet: due right away.
    static func initial(_ now: Date) -> CardSchedule {
        CardSchedule(easeFactor: defaultEase, intervalDays: 0, repetitions: 0, dueAt: now)
    }

    var isMastered: Bool { intervalDays >= Self.masteredIntervalDays }

    func isDue(_ now: Date) -> Bool { dueAt <= now }

    /// The schedule after reviewing the card `now` with `grade`.
    func next(_ grade: ReviewGrade, now: Date, calendar: Calendar = .current) -> CardSchedule {
        let miss = Double(5 - grade.quality)
        let ease = max(Self.minimumEase, easeFactor + 0.1 - miss * (0.08 + miss * 0.02))

        if grade == .again {
            return CardSchedule(
                easeFactor: ease,
                intervalDays: 0,
                repetitions: 0,
                dueAt: now.addingTimeInterval(Self.relearnDelay)
            )
        }

        let repetitions = repetitions + 1
        let base = switch repetitions {
        case 1: 1
        case 2: 6
        default: Int((Double(intervalDays) * ease).rounded())
        }
        let interval = switch grade {
        case .hard: min(max(Int((Double(base) * 0.8).rounded()), 1), base)
        case .easy: Int((Double(base) * 1.3).rounded()) + 1
        case .again, .good: base
        }
        return CardSchedule(
            easeFactor: ease,
            intervalDays: interval,
            repetitions: repetitions,
            // Calendar days, so a DST change doesn't shift the time of day.
            dueAt: calendar.date(byAdding: .day, value: interval, to: now) ?? now
        )
    }
}
