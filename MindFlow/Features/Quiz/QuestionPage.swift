import SwiftUI

struct QuestionPage: View {
    let question: QuizQuestion
    let number: Int
    let total: Int
    let progress: Double
    let selectedIndex: Int?
    let onSelect: (Int) -> Void
    let onNext: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    ProgressView(value: progress)
                        .animation(Theme.Motion.standard, value: progress)
                    Text("Question \(number) of \(total)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text(question.question)
                    .font(.title2.bold())

                VStack(spacing: 12) {
                    ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                        QuizOptionButton(
                            text: option,
                            letter: String(UnicodeScalar(UInt8(65 + index))),
                            state: state(of: index),
                            action: { onSelect(index) }
                        )
                    }
                }

                if selectedIndex != nil, !question.explanation.isEmpty {
                    HStack(alignment: .top, spacing: 12) {
                        IconTile(symbol: "lightbulb.fill", color: .yellow, size: 34)
                        Text(question.explanation)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .card(padding: 16, cornerRadius: Theme.Radius.medium)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(Theme.Spacing.page)
            .animation(Theme.Motion.standard, value: selectedIndex)
        }
        .safeAreaInset(edge: .bottom) {
            if selectedIndex != nil {
                Button(action: onNext) {
                    Text(number == total ? "See results" : "Next question")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .padding(.horizontal, Theme.Spacing.page)
                .padding(.bottom, 8)
                .readableBar()
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private func state(of index: Int) -> QuizOptionButton.State {
        guard let selectedIndex else { return .idle }
        if index == question.correctIndex { return .correct }
        if index == selectedIndex { return .wrong }
        return .dimmed
    }
}
