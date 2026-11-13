import SwiftData
import SwiftUI

/// A focused, full-screen quiz on a conversation. Glass stays on the
/// controls; the questions are solid content.
struct QuizView: View {
    let conversation: Conversation

    @Environment(\.dismiss) private var dismiss
    @Environment(AIRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @State private var model = QuizViewModel()
    @State private var showsPaywall = false
    @State private var pathOutcome: PathStepOutcome?

    var body: some View {
        NavigationStack {
            content
                .readableWidth()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .cardBackground()
                .navigationTitle("Quiz")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(role: .close) { dismiss() }
                    }
                    if let source = model.source, model.phase != .loading {
                        ToolbarItem(placement: .topBarTrailing) {
                            SourceBadge(source: source)
                                .padding(.horizontal, 8)
                        }
                    }
                }
        }
        .task { await model.load(conversation: conversation, router: router) }
        .onChange(of: model.phase) { _, phase in
            guard phase == .finished else { return }
            for card in model.reviewCards(for: conversation) { modelContext.insert(card) }
            pathOutcome = conversation.pathStep?.recordQuiz(correct: model.score, of: model.questions.count)
            modelContext.insert(QuizResult(conversation: conversation, correct: model.score, of: model.questions.count))
            modelContext.saveChanges()
        }
        .sensoryFeedback(trigger: model.selectedIndex) { _, selected in
            guard let selected, let current = model.current else { return nil }
            return selected == current.correctIndex ? .success : .error
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                Text("Writing your quiz…")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .failed(let error):
            ContentUnavailableView {
                Label("No quiz this time", systemImage: "exclamationmark.triangle")
            } description: {
                Text(error.localizedDescription)
            } actions: {
                if error == .needsPremium {
                    Button("Get MindFlow Premium") { showsPaywall = true }
                        .buttonStyle(.borderedProminent)
                }
                Button("Try again") {
                    Task { await model.load(conversation: conversation, router: router) }
                }
                .buttonStyle(.bordered)
            }
            .sheet(isPresented: $showsPaywall) { PaywallView() }

        case .question(let index):
            QuestionPage(
                question: model.questions[index],
                number: index + 1,
                total: model.questions.count,
                progress: model.progress,
                selectedIndex: model.selectedIndex,
                onSelect: model.select,
                onNext: { withAnimation(Theme.Motion.standard) { model.next() } }
            )
            .id(index)
            .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)).combined(with: .opacity))

        case .finished:
            ResultPage(questions: model.questions, answers: model.answers, score: model.score, pathOutcome: pathOutcome) { dismiss() }
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
        }
    }
}

private struct QuestionPage: View {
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
                        OptionButton(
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

    private func state(of index: Int) -> OptionButton.State {
        guard let selectedIndex else { return .idle }
        if index == question.correctIndex { return .correct }
        if index == selectedIndex { return .wrong }
        return .dimmed
    }
}

private struct OptionButton: View {
    enum State { case idle, correct, wrong, dimmed }

    let text: String
    let letter: String
    let state: State
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Text(verbatim: letter)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(state == .correct ? .green : state == .wrong ? .red : .accentColor)
                    .frame(width: 30, height: 30)
                    .background(badge, in: .rect(cornerRadius: 9))
                    .accessibilityHidden(true)
                Text(text)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let symbol {
                    Image(systemName: symbol)
                        .font(.title3)
                        .symbolEffect(.bounce, value: state)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .foregroundStyle(foreground)
            .background(background, in: .rect(cornerRadius: Theme.Radius.medium))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .strokeBorder(border, lineWidth: 1.5)
            }
            .opacity(state == .dimmed ? 0.55 : 1)
        }
        .buttonStyle(.plain)
        .disabled(state != .idle)
        .accessibilityValue(accessibilityValue)
    }

    private var symbol: String? {
        switch state {
        case .correct: "checkmark.circle.fill"
        case .wrong: "xmark.circle.fill"
        default: nil
        }
    }

    private var foreground: Color {
        switch state {
        case .correct: .green
        case .wrong: .red
        default: .primary
        }
    }

    private var background: AnyShapeStyle {
        switch state {
        case .correct: AnyShapeStyle(.green.opacity(0.12))
        case .wrong: AnyShapeStyle(.red.opacity(0.12))
        default: AnyShapeStyle(Color.surface)
        }
    }

    private var badge: Color {
        switch state {
        case .correct: .green.opacity(0.15)
        case .wrong: .red.opacity(0.15)
        default: .accentColor.opacity(0.12)
        }
    }

    private var border: Color {
        switch state {
        case .correct: .green.opacity(0.6)
        case .wrong: .red.opacity(0.6)
        default: .clear
        }
    }

    private var accessibilityValue: Text {
        switch state {
        case .correct: Text("Correct answer")
        case .wrong: Text("Your answer, incorrect")
        default: Text(verbatim: "")
        }
    }
}

private struct ResultPage: View {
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
                HStack(spacing: 12) {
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
        .safeAreaInset(edge: .bottom) {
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
    }
}

/// The share of right answers as a ring, filling in when it appears.
private struct ScoreRing: View {
    let ratio: Double
    let symbol: String
    @State private var shown = 0.0

    var body: some View {
        ZStack {
            Circle()
                .stroke(.tint.opacity(0.15), lineWidth: 12)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(.tint, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.tint)
                    .symbolEffect(.bounce, options: .nonRepeating)
                Text(ratio, format: .percent.precision(.fractionLength(0)))
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .monospacedDigit()
            }
        }
        .frame(width: 132, height: 132)
        .padding(.top, 4)
        .onAppear {
            withAnimation(.smooth(duration: 0.9).delay(0.15)) { shown = max(ratio, 0.001) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(ratio, format: .percent.precision(.fractionLength(0))))
    }
}

private struct ResultStat: View {
    let symbol: String
    let color: Color
    let value: Int
    let label: LocalizedStringKey

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol, color: color, size: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(value, format: .number)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                Text(label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .card(padding: 14, cornerRadius: Theme.Radius.medium)
        .accessibilityElement(children: .combine)
    }
}

/// One question, whether it was right, and the right answer when it wasn't.
private struct AnswerRow: View {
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
        .accessibilityValue(Text(question.question))
    }
}

/// A small symbol tight against its text.
private struct AnswerLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            configuration.icon.font(.caption2.weight(.bold))
            configuration.title.fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// What the quiz did for the learning path its lesson belongs to.
private struct PathOutcomeView: View {
    let outcome: PathStepOutcome

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(outcome.passed ? .green : .orange)
                .symbolEffect(.bounce, options: .nonRepeating)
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

/// Offers review reminders right after a quiz added cards: the moment they
/// make sense. Shown once, while reminders are off.
private struct ReminderOffer: View {
    @Environment(ReviewReminders.self) private var reminders
    @State private var isShown = false

    var body: some View {
        Group {
            if isShown {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Get a nudge when cards are due?", systemImage: "bell.badge")
                        .font(.headline)
                    HStack(spacing: 10) {
                        Button("Remind me") {
                            Task {
                                await reminders.setEnabled(true)
                                withAnimation { isShown = false }
                            }
                        }
                        .buttonStyle(.glassProminent)
                        Button("Not now") {
                            reminders.markOffered()
                            withAnimation { isShown = false }
                        }
                        .buttonStyle(.glass)
                    }
                    .font(.subheadline.weight(.semibold))
                }
                .card(padding: 16, cornerRadius: Theme.Radius.medium)
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .onAppear {
            // Decided once, so turning them on doesn't hide the card mid-tap.
            isShown = reminders.shouldOffer
        }
    }
}
