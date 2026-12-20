import SwiftUI

/// Answers a spoken quiz question: the learner says the phrase once, without
/// hearing it first, and `onRated` gets how it went. A check that fails (no
/// network, say) isn't an attempt: they can record again.
struct SpokenAnswer: View {
    let phrase: String
    let language: PracticeLanguage
    /// The answer is revealed: the phrase shows, to hear and say again.
    let isAnswered: Bool
    let onRated: (PronunciationFeedback.Rating) -> Void
    /// Answers by picking an option instead.
    let onCantSpeak: () -> Void

    @Environment(AIRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model = PhrasePracticeModel()

    private var isRecording: Bool { model.step == .recording }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isAnswered {
                answer
            } else {
                controls
            }
            status
        }
        .animation(Theme.Motion.standard, value: model.step)
        .animation(Theme.Motion.standard, value: isAnswered)
        .onChange(of: model.feedback) { _, feedback in
            if let feedback, !isAnswered { onRated(feedback.rating) }
        }
        .onDisappear { model.stop() }
    }

    private var controls: some View {
        VStack(spacing: 8) {
            Button {
                Task {
                    if isRecording {
                        await model.finishRecording(phrase: phrase, language: language, router: router)
                    } else {
                        await model.startRecording(router: router)
                    }
                }
            } label: {
                Label(isRecording ? "Done" : "Say it", systemImage: isRecording ? "stop.fill" : "mic.fill")
                    .symbolEffect(.pulse, isActive: isRecording)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .tint(isRecording ? .red : .accentColor)
            .accessibilityValue(isRecording ? Text("Recording") : Text(verbatim: ""))
            .controlSize(.large)
            .disabled(model.step == .checking)

            Button("Can't speak now", action: onCantSpeak)
                .controlSize(.large)
                .disabled(isRecording || model.step == .checking)
        }
    }

    /// The phrase that was asked for, with a way to hear it.
    private var answer: some View {
        HStack(spacing: 12) {
            Text(phrase, spokenIn: language.tag)
                .font(.title3.bold())
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                model.listen(to: phrase, in: language)
            } label: {
                Label("Listen", systemImage: "speaker.wave.2.fill")
                    .labelStyle(.iconOnly)
                    .symbolEffect(.variableColor.iterative, isActive: model.isSpeaking)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
        }
        .card(padding: 16, cornerRadius: Theme.Radius.medium)
        .transition(.opacity)
    }

    @ViewBuilder
    private var status: some View {
        switch model.step {
        case .idle:
            EmptyView()
        case .recording:
            Label("Listening… tap Done when you've said it.", systemImage: "waveform")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .symbolEffect(.variableColor.iterative)
        case .checking:
            HStack(spacing: 12) {
                ProgressView()
                Text("Checking your pronunciation…")
                    .foregroundStyle(.secondary)
            }
        case .done:
            if let feedback = model.feedback {
                FeedbackCard(feedback: feedback)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        case .failed(let error):
            Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        case .micDenied:
            VStack(alignment: .leading, spacing: 12) {
                Label("MindFlow needs the microphone to hear you.", systemImage: "mic.slash")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Allow in Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.glass)
            }
        }
    }
}
