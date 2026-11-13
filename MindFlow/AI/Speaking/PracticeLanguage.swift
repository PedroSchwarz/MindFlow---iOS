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
