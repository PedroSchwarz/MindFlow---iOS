import AVFoundation
import SwiftUI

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
