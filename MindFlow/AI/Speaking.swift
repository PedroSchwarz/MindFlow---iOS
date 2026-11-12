import Foundation

/// A language the learner practices hearing and saying in its lessons.
nonisolated enum PracticeLanguage: String, CaseIterable, Identifiable, Sendable {
    case english = "en-US"
    case spanish = "es-ES"
    case portuguese = "pt-BR"
    case french = "fr-FR"
    case german = "de-DE"
    case italian = "it-IT"
    case dutch = "nl-NL"
    case polish = "pl-PL"
    case swedish = "sv-SE"
    case russian = "ru-RU"
    case turkish = "tr-TR"
    case arabic = "ar-SA"
    case hindi = "hi-IN"
    case japanese = "ja-JP"
    case korean = "ko-KR"
    case chinese = "zh-CN"

    var id: String { rawValue }

    /// BCP 47, for the voice and the model.
    var tag: String { rawValue }

    /// What it calls itself, so it reads the same in every app language.
    var nativeName: String {
        switch self {
        case .english: "English"
        case .spanish: "Español"
        case .portuguese: "Português"
        case .french: "Français"
        case .german: "Deutsch"
        case .italian: "Italiano"
        case .dutch: "Nederlands"
        case .polish: "Polski"
        case .swedish: "Svenska"
        case .russian: "Русский"
        case .turkish: "Türkçe"
        case .arabic: "العربية"
        case .hindi: "हिन्दी"
        case .japanese: "日本語"
        case .korean: "한국어"
        case .chinese: "中文"
        }
    }

    /// The tag when listed; otherwise the first in the same language, so
    /// "de" or "de-AT" still find German. `nil` for anything else.
    init?(tag: String?) {
        guard let wanted = tag?.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "_", with: "-").lowercased(),
            !wanted.isEmpty
        else { return nil }
        let base = wanted.split(separator: "-").first.map(String.init) ?? wanted
        guard let match = Self.allCases.first(where: { $0.tag.lowercased() == wanted })
            ?? Self.allCases.first(where: { $0.tag.lowercased().hasPrefix(base + "-") })
        else { return nil }
        self = match
    }
}

/// In lessons practicing a language, each phrase to hear and say is a
/// Markdown link to `speak:`, like `[Guten Morgen](speak:)`.
nonisolated enum SpeakLinks {
    private static func pattern() -> Regex<(Substring, Substring)> {
        /\[([^\[\]\n]+)\]\(speak:[^)\s]*\)/
    }

    /// `text` with each speak link reduced to its phrase, for places that
    /// show or send it as plain text.
    static func stripped(_ text: String) -> String {
        text.replacing(pattern()) { String($0.output.1) }
    }

    /// `text` with each speak link carrying its phrase, so a tap knows what
    /// to practice: `[Hallo](speak:Hallo)`, percent-encoded.
    static func addressed(_ text: String) -> String {
        text.replacing(pattern()) { match in
            let phrase = String(match.output.1)
            let encoded = phrase.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
            return "[\(phrase)](speak:\(encoded))"
        }
    }

    /// The phrase a tapped speak link stands for.
    static func phrase(in url: URL) -> String? {
        guard url.scheme == "speak" else { return nil }
        return String(url.absoluteString.dropFirst("speak:".count)).removingPercentEncoding
    }

    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )
}

/// What the model made of one attempt at saying a phrase.
nonisolated struct PronunciationFeedback: Codable, Equatable, Sendable {
    /// How close it came. Coarse on purpose: finer scores vary from one try
    /// to the next.
    enum Rating: String, Codable, CaseIterable, Sendable {
        case good, close, tryAgain
    }

    static let maxTips = 3

    /// What the learner said, as the model heard it.
    var heard: String
    var rating: Rating
    /// The sounds to work on, one short sentence each; empty when good.
    var tips: [String]

    /// Trimmed, with at most `maxTips` non-empty tips.
    var cleaned: PronunciationFeedback {
        PronunciationFeedback(
            heard: heard.trimmingCharacters(in: .whitespacesAndNewlines),
            rating: rating,
            tips: tips
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .prefix(Self.maxTips)
                .map(\.self)
        )
    }
}
