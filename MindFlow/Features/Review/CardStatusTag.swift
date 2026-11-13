import SwiftUI

/// Where a card is in learning: new, being relearned, learning or mastered.
struct CardStatusTag: View {
    let card: ReviewCard

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(color.opacity(0.14), in: .capsule)
    }

    private var isNew: Bool { card.lastReviewedAt == nil }
    private var isRelearning: Bool { !isNew && card.repetitions == 0 }

    private var title: LocalizedStringKey {
        if isNew { return "New" }
        if isRelearning { return "Relearning" }
        return card.schedule.isMastered ? "Mastered" : "Learning"
    }

    private var symbol: String {
        if isNew { return "sparkles" }
        if isRelearning { return "arrow.counterclockwise" }
        return card.schedule.isMastered ? "checkmark.seal.fill" : "chart.line.uptrend.xyaxis"
    }

    private var color: Color {
        if isNew { return .accentColor }
        if isRelearning { return .orange }
        return card.schedule.isMastered ? .green : .teal
    }
}
