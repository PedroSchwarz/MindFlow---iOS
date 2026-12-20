import SwiftUI

struct ResultPage: View {
    let questions: [QuizQuestion]
    let answers: [Int?]
    let score: Int
    let pathOutcome: PathStepOutcome?
    let onDone: () -> Void

    private var total: Int { questions.count }
    private var ratio: Double { total == 0 ? 0 : Double(score) / Double(total) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                hero
                AdaptiveStack(spacing: 12) {
                    ResultStat(symbol: "checkmark", color: .green, value: score, label: "Correct")
                    ResultStat(symbol: "xmark", color: .orange, value: total - score, label: "Missed")
                }
                if let pathOutcome {
                    PathOutcomeView(outcome: pathOutcome)
                }
                ReminderOffer()
                CardSection(
                    title: "Your answers",
                    footer: total - score == 0
                        ? "Every question is now a card in Review."
                        : "The questions you missed are ready in Review."
                ) {
                    VStack(spacing: 10) {
                        ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
                            AnswerRow(
                                number: index + 1,
                                question: question,
                                answer: index < answers.count ? answers[index] : nil
                            )
                        }
                    }
                }
                .padding(.top, 8)
            }
            .padding(Theme.Spacing.page)
        }
        .safeAreaBar(edge: .bottom) {
            Button(action: onDone) {
                Text("Done")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.bottom, 8)
            .readableBar()
        }
        .sensoryFeedback(.success, trigger: true)
        .task {
            // Once the page has settled: VoiceOver drops what's said mid-transition.
            try? await Task.sleep(for: .seconds(0.6))
            guard !Task.isCancelled else { return }
            AccessibilityNotification.Announcement(String(localized: "Quiz finished. \(score) of \(total) right.")).post()
        }
    }

    private var hero: some View {
        VStack(spacing: 16) {
            ScoreRing(ratio: ratio, symbol: ratio >= 0.8 ? "star.fill" : ratio >= 0.5 ? "hand.thumbsup.fill" : "arrow.clockwise")
            VStack(spacing: 6) {
                Text(ratio >= 0.8 ? "You've got this." : ratio >= 0.5 ? "Nice work." : "Worth another read.")
                    .font(.title2.bold())
                Text(ratio >= 0.8 ? "\(score) of \(total) right. Review will help it stick." : ratio >= 0.5 ? "\(score) of \(total) right. Review the misses and try again." : "\(score) of \(total) right. You'll get there.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .card(padding: 24, cornerRadius: Theme.Radius.extraLarge)
        .accessibilityElement(children: .combine)
    }
}
