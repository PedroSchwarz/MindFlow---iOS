import Foundation

extension PracticeLanguage {
    /// The language a path's goal is about learning to speak, like German in
    /// "I want to learn German for a trip to Europe". `nil` when the goal
    /// names no language, gives no sign of wanting to use it, or is about
    /// something else to do with it ("the history of the German empire").
    ///
    /// The planner is asked to tell this too, but the on-device model often
    /// misses it, so the obvious cases don't depend on it.
    nonisolated static func learned(in goal: String) -> PracticeLanguage? {
        let words = Set(
            goal.lowercased()
                .split { !$0.isLetter }
                .map(String.init)
        )
        guard words.isDisjoint(with: otherSubjects) else { return nil }
        let wantsToUseIt = !words.isDisjoint(with: usingALanguage)

        for language in allCases {
            for name in language.namesInGoals {
                if name.unicodeScalars.allSatisfy({ $0.value < 0x0250 }) {
                    // Latin script: a whole word, with a sign of using it.
                    guard wantsToUseIt, words.contains(name) else { continue }
                    // "polish" is also a verb: only the capitalised word counts.
                    if language == .polish, !goal.contains("Polish"), name == "polish" { continue }
                    return language
                } else if goal.contains(name) {
                    // Written in its own script, it's about the language.
                    return language
                }
            }
        }
        return nil
    }

    /// Lowercased names for it in the app's languages (English, Spanish,
    /// Portuguese) and its own.
    private nonisolated var namesInGoals: [String] {
        switch self {
        case .english: ["english", "inglés", "ingles", "inglês"]
        case .spanish: ["spanish", "español", "espanol", "espanhol", "castellano"]
        case .portuguese: ["portuguese", "portugués", "portugues", "português"]
        case .french: ["french", "français", "francais", "francés", "frances", "francês"]
        case .german: ["german", "deutsch", "alemán", "aleman", "alemão", "alemao"]
        case .italian: ["italian", "italiano"]
        case .dutch: ["dutch", "nederlands", "neerlandés", "holandés", "holandes", "holandês", "neerlandês"]
        case .polish: ["polish", "polski", "polaco", "polonês", "polones"]
        case .swedish: ["swedish", "svenska", "sueco"]
        case .russian: ["russian", "ruso", "russo", "русский"]
        case .turkish: ["turkish", "türkçe", "turco"]
        case .arabic: ["arabic", "árabe", "arabe", "العربية"]
        case .hindi: ["hindi", "हिन्दी", "हिंदी"]
        case .japanese: ["japanese", "japonés", "japones", "japonês", "日本語"]
        case .korean: ["korean", "coreano", "한국어"]
        case .chinese: ["chinese", "mandarin", "chino", "chinês", "chines", "mandarín", "mandarim", "中文", "普通话"]
        }
    }

    /// Words that show the learner wants to use the language: learn, speak,
    /// get by on a trip.
    private nonisolated static let usingALanguage: Set<String> = [
        // English
        "learn", "learning", "speak", "speaking", "talk", "talking", "say", "conversation",
        "conversational", "fluent", "fluency", "phrases", "vocabulary", "pronounce", "pronunciation",
        "understand", "practice", "practise", "study", "basics", "beginner", "trip", "travel",
        "travelling", "traveling", "vacation", "holiday", "move", "moving",
        // Spanish
        "aprender", "hablar", "conversar", "conversación", "practicar", "estudiar", "entender",
        "frases", "vocabulario", "pronunciación", "viaje", "viajar", "vacaciones", "fluido",
        // Portuguese
        "falar", "conversação", "praticar", "estudar", "vocabulário", "pronúncia",
        "viagem", "viajar", "férias", "fluente",
    ]

    /// Subjects about a language or its country rather than speaking it.
    private nonisolated static let otherSubjects: Set<String> = [
        // English
        "history", "literature", "linguistics", "poetry", "poets", "novels", "philosophy", "empire",
        "war", "wars", "cuisine", "cooking", "food", "recipes", "architecture", "art", "politics",
        "economy", "wine", "wines",
        // Spanish
        "historia", "literatura", "lingüística", "linguística", "poesía", "filosofía", "imperio",
        "guerra", "cocina", "comida", "recetas", "arquitectura", "arte", "política", "economía", "vino",
        // Portuguese
        "história", "poesia", "filosofia", "império", "culinária", "receitas", "arquitetura",
        "economia", "vinho",
    ]
}
