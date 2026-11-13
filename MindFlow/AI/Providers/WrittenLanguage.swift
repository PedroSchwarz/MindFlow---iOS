import Foundation
import NaturalLanguage

/// The language a learner writes in, so a path explains in it: "I want to
/// learn German" is written in English, so its lessons explain in English
/// and only the German being taught is in German.
nonisolated enum WrittenLanguage {
    /// Below this, a short text like "Learn German" isn't trusted to say
    /// which language it is.
    static let minimumConfidence = 0.6

    /// The English name of the language `text` is written in, like
    /// "English" or "Portuguese", for prompts. Falls back to the device's
    /// language when the text is too short or mixed to tell.
    static func name(of text: String, fallback: Locale = .current) -> String {
        let code = code(of: text) ?? fallback.language.languageCode?.identifier ?? "en"
        return Locale(identifier: "en").localizedString(forLanguageCode: code) ?? "English"
    }

    /// The BCP 47 language code `text` is written in, when it's clear.
    static func code(of text: String) -> String? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let (language, confidence) = recognizer.languageHypotheses(withMaximum: 1).first,
              confidence >= minimumConfidence,
              language != .undetermined
        else { return nil }
        return language.rawValue
    }
}
