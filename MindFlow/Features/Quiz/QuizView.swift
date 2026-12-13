import SwiftData
import SwiftUI

/// A focused, full-screen quiz on a conversation. Glass stays on the
/// controls; the questions are solid content.
struct QuizView: View {
    let conversation: Conversation

    @Environment(\.dismiss) private var dismiss
    @Environment(AIRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
        .task { await load() }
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
        .onChange(of: model.selectedIndex) { _, selected in
            // A spoken answer is announced by its feedback card instead.
            guard let selected, let current = model.current, !current.isSpoken else { return }
            let result = selected == current.correctIndex
                ? String(localized: "Correct!")
                : String(localized: "Incorrect. The correct answer is \(current.correctAnswer)")
            AccessibilityNotification.Announcement(result).post()
        }
    }

    /// Spoken questions only when an answer can be rated.
    private func load() async {
        let canCheckSpeech = (try? router.pronunciationProvider()) != nil
        await model.load(conversation: conversation, router: router, canCheckSpeech: canCheckSpeech)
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
                    Task { await load() }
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
                language: model.practiceLanguage,
                onSelect: model.select,
                onSpoken: model.answerSpoken,
                onCantSpeak: { withAnimation(Theme.Motion.standard) { model.cantSpeak() } },
                onNext: { withAnimation(Theme.Motion.standard) { model.next() } }
            )
            .id(index)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)).combined(with: .opacity))

        case .finished:
            ResultPage(questions: model.questions, answers: model.answers, score: model.score, pathOutcome: pathOutcome) { dismiss() }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.95)))
        }
    }
}
