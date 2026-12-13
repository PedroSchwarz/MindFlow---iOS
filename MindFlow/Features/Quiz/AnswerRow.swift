import SwiftUI

/// One question, whether it was right, and the right answer when it wasn't.
struct AnswerRow: View {
    let number: Int
    let question: QuizQuestion
    let answer: Int?

    private var isCorrect: Bool { answer == question.correctIndex }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconTile(
                symbol: isCorrect ? "checkmark" : "xmark",
                color: isCorrect ? .green : .orange,
                size: 30
            )
            VStack(alignment: .leading, spacing: 6) {
                Text(question.question)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if !isCorrect, let answer, question.options.indices.contains(answer) {
                    Label(question.options[answer], systemImage: "xmark")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .labelStyle(AnswerLabelStyle())
                }
                if question.options.indices.contains(question.correctIndex) {
                    Label(question.options[question.correctIndex], systemImage: "checkmark")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.green)
                        .labelStyle(AnswerLabelStyle())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .card(padding: 14, cornerRadius: Theme.Radius.medium)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isCorrect ? Text("Question \(number), correct") : Text("Question \(number), missed"))
        .accessibilityValue(Text(verbatim: spokenSummary))
    }

    /// The question, the answer given when it was wrong, and the right one.
    private var spokenSummary: String {
        var parts = [question.question]
        if !isCorrect, let answer, question.options.indices.contains(answer) {
            parts.append(String(localized: "Your answer: \(question.options[answer])"))
        }
        if question.options.indices.contains(question.correctIndex) {
            parts.append(String(localized: "Correct answer: \(question.options[question.correctIndex])"))
        }
        return parts.joined(separator: "\n")
    }
}
