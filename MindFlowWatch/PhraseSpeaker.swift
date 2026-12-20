import AVFoundation
import Observation

/// Reads a phrase aloud with the system voice for its language.
@Observable
final class PhraseSpeaker {
    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()

    /// Without a `language`, as in a lesson whose path stopped practicing
    /// one, the voice for the watch's own language reads it.
    func speak(_ phrase: String, in language: PracticeLanguage?) {
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        let utterance = AVSpeechUtterance(string: phrase)
        if let language {
            utterance.voice = AVSpeechSynthesisVoice(language: language.tag)
        }
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        synthesizer.speak(utterance)
    }
}
