import SwiftData
import SwiftUI

/// The cards due now, one at a time: recall, reveal, grade.
struct WatchReviewView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \ReviewCard.dueAt) private var cards: [ReviewCard]
    @State private var model = ReviewSessionModel()

    var body: some View {
        Group {
            if cards.isEmpty {
                ContentUnavailableView {
                    Label("No cards yet", systemImage: "rectangle.stack")
                } description: {
                    Text("Take a quiz after a lesson on iPhone and its questions become cards.")
                }
            } else if case let due = model.due(cards), let card = due.first {
                session(card, dueCount: due.count)
            } else {
                caughtUp
            }
        }
        .navigationTitle("Review")
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refresh() }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: model.reviewedCount)
    }

    private func session(_ card: ReviewCard, dueCount: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("^[\(dueCount) card](inflect: true) left")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let topic = card.topic {
                    Label {
                        Text(topic.name)
                    } icon: {
                        Image(systemName: topic.symbol)
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(topic.color)
                }
                Text(card.front)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)

                if model.isRevealed {
                    Divider()
                    MarkdownView(text: card.back)
                    grades(for: card)
                        .padding(.top, 4)
                } else {
                    Text("Recall the answer, then tap to check.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Show answer") { model.reveal() }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(.horizontal, 6)
        }
        // Each card starts at its top.
        .id(card.id)
    }

    /// Two by two, so each grade is a comfortable tap.
    private func grades(for card: ReviewCard) -> some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            ForEach([[ReviewGrade.again, .hard], [.good, .easy]], id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { grade in
                        Button {
                            self.grade(card, grade)
                        } label: {
                            Text(grade.title)
                                .font(.footnote.weight(.semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(grade.tint)
                    }
                }
            }
        }
    }

    private var caughtUp: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.green)
                    .accessibilityHidden(true)
                Text(model.reviewedCount > 0 ? "Session done" : "All caught up")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                if model.reviewedCount > 0 {
                    Text("^[\(model.reviewedCount) card](inflect: true) reviewed.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if let next = cards.min(by: { $0.dueAt < $1.dueAt }) {
                    VStack(spacing: 2) {
                        Text("Next card")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(next.dueAt, format: .relative(presentation: .named))
                            .font(.footnote.weight(.semibold))
                    }
                    .padding(.top, 6)
                    .accessibilityElement(children: .combine)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }

    private func grade(_ card: ReviewCard, _ grade: ReviewGrade) {
        model.grade(card, grade, in: modelContext)
        modelContext.saveChanges()
    }
}

#if DEBUG
#Preview {
    NavigationStack { WatchReviewView() }
        .modelContainer(WatchSampleData.container())
}
#endif
