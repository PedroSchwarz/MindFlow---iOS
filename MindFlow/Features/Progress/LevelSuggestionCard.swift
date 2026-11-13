import SwiftUI

struct LevelSuggestionCard: View {
    let recommendation: LevelRecommendation
    @AppStorage(LessonMode.storageKey) private var mode = LessonMode.student

    private var message: LocalizedStringKey {
        let accuracy = recommendation.accuracy.formatted(.percent.precision(.fractionLength(0)))
        let basedOn = String(localized: recommendation.basedOn.shortLabel)
        switch recommendation.change {
        case .stepUp: return "You've scored \(accuracy) in recent \(basedOn) quizzes. Ready for more depth."
        case .stepDown: return "Recent \(basedOn) quizzes scored \(accuracy). A gentler level will help it stick."
        case .reviewFirst: return "Quizzes are going well, but some cards keep slipping. Review them before stepping up."
        case .keep where recommendation.quizCount < 2: return "Take another quiz and MindFlow will suggest a level."
        case .keep: return "Recent quizzes scored \(accuracy). This level fits you."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconTile(symbol: recommendation.level.symbol, size: 40)
                Text("Suggested level: \(Text(recommendation.level.shortLabel))")
                    .font(.headline)
            }
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if mode != recommendation.level {
                Button("Use \(Text(recommendation.level.shortLabel)) for new lessons") {
                    withAnimation { mode = recommendation.level }
                }
                .buttonStyle(.glass)
                .font(.subheadline.weight(.semibold))
            } else if recommendation.change != .keep || recommendation.quizCount >= 2 {
                Label("New lessons use this level", systemImage: "checkmark")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .card(padding: 20)
    }
}
