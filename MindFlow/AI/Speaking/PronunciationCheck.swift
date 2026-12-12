import AVFoundation
import Foundation
import Speech

/// Rates an attempt at a phrase without the recording leaving the device: it
/// is transcribed here, the words are compared with the phrase, and a model
/// explains the ones that didn't come through.
///
/// Transcription hears words, not sounds: it catches a word that came out
/// wrong or unclear, not an accent on a word that was still understood.
enum PronunciationCheck {
    static func feedback(
        phrase: String,
        language: PracticeLanguage,
        recording: URL,
        provider: AppleModelProvider,
        explainIn: String
    ) async throws -> PronunciationFeedback {
        let heard = try await transcribe(recording, in: language)
        guard !heard.isEmpty else { throw AIError.notHeard }
        let rating = rating(heard: heard, target: phrase, in: language)
        guard rating != .good else {
            return PronunciationFeedback(heard: heard, rating: .good, tips: [])
        }
        let tips = try await tips(phrase: phrase, heard: heard, language: language, provider: provider, explainIn: explainIn)
        return PronunciationFeedback(heard: heard, rating: rating, tips: tips).cleaned
    }

    /// Tips for the words of `phrase` that didn't come through in `heard`.
    /// The words are found here, so the model only explains how to say
    /// them; a tip about anything else is dropped.
    static func tips(
        phrase: String,
        heard: String,
        language: PracticeLanguage,
        provider: AppleModelProvider,
        explainIn: String
    ) async throws -> [String] {
        let missed = missedWords(heard: heard, target: phrase, in: language)
        let tips = try await provider.pronunciationTips(
            instructions: Prompts.pronunciation(language, explainIn: explainIn),
            phrase: phrase,
            heard: heard,
            missed: missed,
            language: Prompts.languageName(explainIn)
        )
        let cleaned = PronunciationFeedback(heard: heard, rating: .close, tips: tips).cleaned.tips
        let onTarget = cleaned.filter { tip in
            let words = Set(units(tip, in: language))
            return missed.contains { words.contains($0.lowercased()) || tip.lowercased().contains($0.lowercased()) }
        }
        return onTarget.isEmpty ? cleaned : onTarget
    }

    /// The words of `target`, as written there, that `heard` doesn't have in
    /// the same order: the ones to work on.
    static func missedWords(heard: String, target: String, in language: PracticeLanguage) -> [String] {
        let said = units(heard, in: language)
        let written = units(target, in: language, folded: false)
        let expected = written.map { $0.lowercased() }
        // Longest common subsequence, then walk it back to see which
        // expected units it used.
        var table = [[Int]](repeating: [Int](repeating: 0, count: expected.count + 1), count: said.count + 1)
        for i in said.indices {
            for j in expected.indices {
                table[i + 1][j + 1] = said[i] == expected[j]
                    ? table[i][j] + 1
                    : max(table[i][j + 1], table[i + 1][j])
            }
        }
        var matched = Set<Int>()
        var i = said.count, j = expected.count
        while i > 0, j > 0 {
            if said[i - 1] == expected[j - 1] {
                matched.insert(j - 1)
                i -= 1
                j -= 1
            } else if table[i - 1][j] >= table[i][j - 1] {
                i -= 1
            } else {
                j -= 1
            }
        }
        var missed: [String] = []
        for index in written.indices where !matched.contains(index) && !missed.contains(written[index]) {
            missed.append(written[index])
        }
        return missed
    }

    /// How much of the phrase came through, in order: good from 90%, close
    /// from 60%. Extra words count against it like missing ones.
    static func rating(heard: String, target: String, in language: PracticeLanguage) -> PronunciationFeedback.Rating {
        let said = units(heard, in: language)
        let expected = units(target, in: language)
        guard !expected.isEmpty, !said.isEmpty else { return .tryAgain }
        let score = Double(matchedInOrder(said, expected)) / Double(max(said.count, expected.count))
        switch score {
        case 0.9...: return .good
        case 0.6...: return .close
        default: return .tryAgain
        }
    }

    /// Words, or characters for languages written without spaces. Case and
    /// punctuation don't count; accents do, since they change the sound.
    private static func units(_ text: String, in language: PracticeLanguage, folded fold: Bool = true) -> [String] {
        let folded = fold ? text.lowercased() : text
        if language == .japanese || language == .chinese {
            return folded.unicodeScalars
                .filter { CharacterSet.letters.contains($0) || CharacterSet.decimalDigits.contains($0) }
                .map { String($0) }
        }
        return folded.components(separatedBy: CharacterSet.letters.union(.decimalDigits).union(.nonBaseCharacters).inverted)
            .filter { !$0.isEmpty }
    }

    /// How many units both share in the same order, gaps allowed.
    private static func matchedInOrder(_ a: [String], _ b: [String]) -> Int {
        var previous = [Int](repeating: 0, count: b.count + 1)
        for unit in a {
            var current = [Int](repeating: 0, count: b.count + 1)
            for (j, other) in b.enumerated() {
                current[j + 1] = unit == other ? previous[j] + 1 : max(previous[j + 1], current[j])
            }
            previous = current
        }
        return previous[b.count]
    }

    /// On-device speech recognition in the practiced language, downloading
    /// its model the first time.
    private static func transcribe(_ url: URL, in language: PracticeLanguage) async throws -> String {
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: language.tag)) else {
            throw AIError.cantListen
        }
        let transcriber = SpeechTranscriber(locale: locale, preset: .transcription)
        if let installation = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await installation.downloadAndInstall()
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        async let text = transcriber.results.reduce(into: "") { text, result in
            text += String(result.text.characters)
        }
        let file = try AVAudioFile(forReading: url)
        if let end = try await analyzer.analyzeSequence(from: file) {
            try await analyzer.finalizeAndFinish(through: end)
        } else {
            await analyzer.cancelAndFinishNow()
        }
        return try await text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
