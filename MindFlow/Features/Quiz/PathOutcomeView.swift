import SwiftUI

/// What the quiz did for the learning path its lesson belongs to.
struct PathOutcomeView: View {
    let outcome: PathStepOutcome

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(outcome.passed ? .green : .orange)
                .symbolEffect(.bounce, options: .nonRepeating)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .card(padding: 16, cornerRadius: Theme.Radius.medium)
        .accessibilityElement(children: .combine)
    }

    private var symbol: String {
        if outcome.isPathComplete { return "flag.checkered" }
        return outcome.passed ? "checkmark.circle.fill" : "arrow.clockwise.circle.fill"
    }

    private var title: LocalizedStringKey {
        if outcome.isPathComplete { return "Path complete" }
        return outcome.passed ? "Step passed" : "Not passed yet"
    }

    private var detail: LocalizedStringKey {
        if outcome.isPathComplete { return "Every step is done. Nicely finished." }
        if outcome.passed, let next = outcome.nextStep { return "Up next: \(next)" }
        if outcome.passed { return "On to the next step." }
        return "Get \(LearningPath.passScore.formatted(.percent)) right to unlock the next step. Reread the lesson and try again."
    }
}
