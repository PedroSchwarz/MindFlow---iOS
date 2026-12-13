import SwiftUI

/// One phrase in a language lesson: hear it with the on-device voice, say
/// it, and (with Premium) hear how close it came.
struct PhrasePracticeView: View {
    let phrase: String
    let language: PracticeLanguage

    @Environment(AIRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model = PhrasePracticeModel()
    @State private var showsPaywall = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 10) {
                            IconTile(symbol: "waveform", size: 32)
                            Text(language.nativeName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.tint)
                        }
                        Text(phrase, spokenIn: language.tag)
                            .font(.title.bold())
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .card(padding: 20, cornerRadius: Theme.Radius.extraLarge)

                    controls

                    status
                        .animation(Theme.Motion.standard, value: model.step)
                }
                .padding(Theme.Spacing.page)
            }
            .cardBackground()
            .navigationTitle("Practice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(role: .close) { dismiss() }
                }
            }
            .sheet(isPresented: $showsPaywall) { PaywallView() }
        }
        .presentationDetents([.medium, .large])
        .onDisappear { model.stop() }
        .sensoryFeedback(trigger: model.feedback) { _, feedback in
            switch feedback?.rating {
            case .good: .success
            case .close: .warning
            case .tryAgain: .error
            case nil: nil
            }
        }
    }

    private var controls: some View {
        GlassEffectContainer(spacing: 12) {
            AdaptiveStack(spacing: 12) {
                Button {
                    model.listen(to: phrase, in: language)
                } label: {
                    Label(model.isSpeaking ? "Playing…" : "Listen", systemImage: "speaker.wave.2.fill")
                        .symbolEffect(.variableColor.iterative, isActive: model.isSpeaking)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glass)
                .disabled(model.step == .recording)

                Button {
                    if model.step == .recording {
                        Task { await model.finishRecording(phrase: phrase, language: language, router: router) }
                    } else {
                        Task { await model.startRecording(router: router) }
                    }
                } label: {
                    Label(
                        model.step == .recording ? "Done" : "Say it",
                        systemImage: model.step == .recording ? "stop.fill" : "mic.fill"
                    )
                    .symbolEffect(.pulse, isActive: model.step == .recording)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .tint(model.step == .recording ? .red : .accentColor)
                .accessibilityValue(model.step == .recording ? Text("Recording") : Text(verbatim: ""))
                .disabled(model.step == .checking)
            }
            .font(.headline)
            .controlSize(.large)
        }
    }

    @ViewBuilder
    private var status: some View {
        switch model.step {
        case .idle:
            Text("Listen first, then say it yourself. With MindFlow Premium, you'll hear how close you came.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
            VStack(alignment: .leading, spacing: 12) {
                Label(error.localizedDescription, systemImage: error == .premiumFeature ? "sparkles" : "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if error == .premiumFeature {
                    Button("Get MindFlow Premium") { showsPaywall = true }
                        .buttonStyle(.glassProminent)
                }
            }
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

#Preview {
    PhrasePracticeView(phrase: "Guten Morgen, wie geht's?", language: .german)
        .environment(AIRouter(cloudAvailable: { false }))
        .environment(SubscriptionStore(listen: false))
}
