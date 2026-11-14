import Foundation

/// Whether the learner is old enough for cloud AI. Gemini's terms don't
/// allow it for anyone under 18, so it's off for good for a minor.
nonisolated enum CloudAge: String {
    case adult
    case minor

    static let minimum = 18

    /// From an age range the system shared for a gate at `minimum`, like
    /// 18 and up or under 18. `nil` when the range doesn't say.
    init?(lowerBound: Int?, upperBound: Int?) {
        if let lowerBound, lowerBound >= Self.minimum {
            self = .adult
        } else if let upperBound, upperBound < Self.minimum {
            self = .minor
        } else {
            return nil
        }
    }

    /// From a birth month (1–12) and year: an adult from the first day of
    /// the month they turn 18, since the day isn't asked.
    init(birthMonth: Int, birthYear: Int, now: Date = .now, calendar: Calendar = .current) {
        let today = calendar.dateComponents([.year, .month], from: now)
        let months = ((today.year ?? 0) - birthYear) * 12 + ((today.month ?? 1) - birthMonth)
        self = months >= Self.minimum * 12 ? .adult : .minor
    }
}
