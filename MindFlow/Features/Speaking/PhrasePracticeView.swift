import AVFoundation
import SwiftUI

/// One phrase in a language lesson: hear it with the on-device voice, say
/// it, and (with Premium) hear from Gemini how close it came.
struct PhrasePracticeView: View {
    let phrase: String
    let language: PracticeLanguage

    @Environment(AIRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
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
                        Text(phrase)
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
            HStack(spacing: 12) {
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
            Text("Listen first, then say it yourself. With MindFlow Premium, Gemini tells you how close you came.")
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
                    .transition(.opacity.combined(with: .move(edge: .top)))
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

/// How an attempt went: the rating, what was heard and what to fix.
private struct FeedbackCard: View {
    let feedback: PronunciationFeedback

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconTile(symbol: symbol, color: color, size: 36)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(color)
            }
            Text(feedback.heard.isEmpty ? "No speech was heard." : "Heard: “\(feedback.heard)”")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ForEach(feedback.tips, id: \.self) { tip in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("•").foregroundStyle(color)
                    Text(tip).font(.subheadline)
                }
            }
        }
        .card(padding: 18, cornerRadius: Theme.Radius.medium)
        .accessibilityElement(children: .combine)
    }

    private var title: LocalizedStringKey {
        switch feedback.rating {
        case .good: "Sounds great"
        case .close: "Almost there"
        case .tryAgain: "Give it another try"
        }
    }

    private var symbol: String {
        switch feedback.rating {
        case .good: "checkmark.circle.fill"
        case .close: "chart.line.uptrend.xyaxis"
        case .tryAgain: "arrow.clockwise.circle.fill"
        }
    }

    private var color: Color {
        switch feedback.rating {
        case .good: .green
        case .close: .orange
        case .tryAgain: .red
        }
    }
}

// MARK: - Model

@MainActor
@Observable
final class PhrasePracticeModel: NSObject, AVSpeechSynthesizerDelegate {
    enum Step: Equatable {
        case idle, recording, checking, done, micDenied
        case failed(AIError)
    }

    /// Longer than any phrase: past it the recording stops on its own.
    static let maxRecording: TimeInterval = 30

    private(set) var step: Step = .idle
    private(set) var feedback: PronunciationFeedback?
    private(set) var isSpeaking = false

    private let synthesizer = AVSpeechSynthesizer()
    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Reads the phrase aloud with the system voice for its language.
    func listen(to phrase: String, in language: PracticeLanguage) {
        guard step != .recording else { return }
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        let utterance = AVSpeechUtterance(string: phrase)
        utterance.voice = AVSpeechSynthesisVoice(language: language.tag)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    /// Checks Premium before asking for the microphone, so free learners
    /// aren't asked for access they can't use yet.
    func startRecording(router: AIRouter) async {
        do {
            _ = try router.pronunciationProvider()
        } catch {
            step = .failed(error as? AIError ?? .unavailable)
            return
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            step = .micDenied
            return
        }
        synthesizer.stopSpeaking(at: .immediate)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("attempt-\(UUID().uuidString).wav")
        // 16 kHz mono PCM: plenty for speech, about 1 MB for the full 30 s.
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
        ]
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker])
            try session.setActive(true)
            let recorder = try AVAudioRecorder(url: url, settings: settings)
            guard recorder.record(forDuration: Self.maxRecording) else { throw AIError.emptyAnswer }
            self.recorder = recorder
            recordingURL = url
            feedback = nil
            step = .recording
        } catch {
            step = .failed(.network(error.localizedDescription))
        }
    }

    /// Stops recording and sends the attempt to Gemini, then deletes it.
    func finishRecording(phrase: String, language: PracticeLanguage, router: AIRouter) async {
        recorder?.stop()
        recorder = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        guard let url = recordingURL else { return }
        recordingURL = nil
        defer { try? FileManager.default.removeItem(at: url) }

        step = .checking
        do {
            let recording = try Data(contentsOf: url)
            let provider = try router.pronunciationProvider()
            feedback = try await provider.pronunciation(
                phrase: phrase,
                language: language,
                recording: recording,
                explainIn: Locale.preferredLanguages.first ?? "en"
            )
            step = .done
        } catch is CancellationError {
            step = .idle
        } catch {
            step = .failed(error as? AIError ?? .network(error.localizedDescription))
        }
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        recorder?.stop()
        recorder = nil
        if let recordingURL { try? FileManager.default.removeItem(at: recordingURL) }
        recordingURL = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in isSpeaking = false }
    }
}

#Preview {
    PhrasePracticeView(phrase: "Guten Morgen, wie geht's?", language: .german)
        .environment(AIRouter(cloud: nil))
        .environment(SubscriptionStore(listen: false))
}
