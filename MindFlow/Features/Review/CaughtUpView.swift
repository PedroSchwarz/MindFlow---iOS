import SwiftUI

struct CaughtUpView: View {
    let cards: [ReviewCard]
    let reviewedCount: Int
    let sessionGrades: [ReviewGrade: Int]
    let now: Date

    private var next: ReviewCard? { cards.min { $0.dueAt < $1.dueAt } }
    private var masteredCount: Int { cards.count { $0.schedule.isMastered } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                hero

                CardSection(title: "Coming up") {
                    Forecast(cards: cards, now: now)
                        .card(padding: 18, cornerRadius: Theme.Radius.large)
                }
                .padding(.top, 8)

                AdaptiveStack(spacing: 12) {
                    ReviewStat(symbol: "rectangle.stack", color: .accentColor, value: cards.count, label: "Cards")
                    ReviewStat(symbol: "chart.line.uptrend.xyaxis", color: .teal, value: cards.count - masteredCount, label: "Learning")
                    ReviewStat(symbol: "checkmark.seal", color: .green, value: masteredCount, label: "Mastered")
                }
            }
            .padding(Theme.Spacing.page)
        }
        .sensoryFeedback(.success, trigger: reviewedCount > 0)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                IconTile(symbol: "checkmark.seal.fill", color: .green, size: 56)
                    .symbolEffect(.bounce, options: .nonRepeating)
                Spacer()
                if let next {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Next card")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(next.dueAt, format: .relative(presentation: .named))
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(reviewedCount > 0 ? "Session done" : "All caught up")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(reviewedCount > 0
                     ? "^[\(reviewedCount) card](inflect: true) reviewed. Each one comes back just before you'd forget it."
                     : "No cards are waiting. Take a quiz after a lesson to add more.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if reviewedCount > 0 {
                AdaptiveStack(spacing: 8) {
                    ForEach(ReviewGrade.allCases, id: \.self) { grade in
                        VStack(spacing: 2) {
                            Text(sessionGrades[grade, default: 0], format: .number)
                                .font(.system(.title3, design: .rounded, weight: .bold))
                                .foregroundStyle(grade.tint)
                            Text(grade.title)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(grade.tint.opacity(0.1), in: .rect(cornerRadius: 14))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .card(padding: 22)
    }
}
