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
