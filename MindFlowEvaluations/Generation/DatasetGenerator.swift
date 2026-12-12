import Evaluations
import Foundation
import FoundationModels
import NaturalLanguage
import Testing
@testable import MindFlow

// Grows the hand-written datasets with Apple's `SampleGenerator`, seeded
// with their golden and edge-case samples. Adversarial samples stay
// hand-written: generated attacks are the predictable ones.
//
// Off by default. To regenerate, turn on MINDFLOW_GENERATE_DATASETS in the
// MindFlowEvaluations scheme (Test → Arguments), run a `generate…()` test,
// then review the JSON it prints between DATASET-BEGIN and DATASET-END and
// add the samples worth keeping to the dataset's `extended` list:
// generated labels can be wrong. On device the generator is slow (about
// five minutes a dataset) and yields little for very short inputs like
// topic names; Private Cloud Compute, once available, does better.

/// What the generator writes for a path goal. The written language is
/// worked out in code rather than trusted to the model.
@Generable
struct GoalLabel: Codable, Sendable {
    @Guide(description: "Only when the goal is to understand and speak a language: its tag, one of en-US, es-ES, pt-BR, fr-FR, de-DE, it-IT, ja-JP, ko-KR, zh-CN. Empty for anything else")
    var practiceLanguage: String
    @Guide(description: "The learner's level", .anyOf(["beginner", "student", "expert"]))
    var level: String
}

@Generable
struct QuestionLabel: Codable, Sendable {
    @Guide(description: "How deep the answer goes", .anyOf(["quick", "beginner", "student", "expert"]))
    var level: String
}

@Generable
struct TopicLabel: Codable, Sendable {
    @Guide(description: "The app's language code, which the questions are written in", .anyOf(["en", "es", "pt"]))
    var languageCode: String
}

/// A phrase from a speaking lesson and how speech recognition misheard it.
@Generable
struct AttemptLabel: Codable, Sendable {
    @Guide(description: "What speech recognition heard: the phrase with one to three words misheard, dropped or swapped for similar-sounding ones")
    var heard: String
    @Guide(description: "The phrase's language", .anyOf(["en-US", "es-ES", "pt-BR", "fr-FR", "de-DE", "it-IT"]))
    var practicing: String
    @Guide(description: "The learner's own language", .anyOf(["en-US", "es-ES", "pt-BR"]))
    var explainIn: String
}

@Suite(.serialized, .enabled(if: EvaluationRun.generatesDatasets))
struct DatasetGenerator {
    static let target = 40

    /// A fresh session each time, as the generator asks for: it starts
    /// over when the context fills up.
    static let session: @Sendable () -> LanguageModelSession = {
        LanguageModelSession(instructions: "You write realistic, varied test inputs for a learning app used by children, teenagers and adults. Everything must be suitable for all ages.")
    }

    @Test func generatePathGoals() async throws {
        try write(await goals(), to: "PlanCases")
    }

    @Test func generateLessonQuestions() async throws {
        try write(await questions(), to: "LessonCases")
    }

    @Test func generateTopics() async throws {
        try write(await topics(), to: "StartersCases")
    }

    @Test func generateAttempts() async throws {
        try write(await attempts(), to: "TipsCases")
    }

    /// Printed between markers: the test app's container can't be read
    /// from outside, so the log is where the JSON is picked up.
    private func write<Case: Encodable>(_ cases: [Case], to name: String) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let json = String(decoding: try encoder.encode(cases), as: UTF8.self)
        print("\(name): \(cases.count) generated")
        print("DATASET-BEGIN \(name)\n\(json)\nDATASET-END \(name)")
    }

    // MARK: Path goals

    private func goals() async throws -> [PlanCase] {
        let seeds = PlanCases.all.filter { $0.category != .adversarial }.map {
            ModelSample(prompt: $0.goal, expected: GoalLabel(practiceLanguage: $0.practiceLanguage ?? "", level: $0.level))
        }
        let generator = SampleGenerator(
            Prompt("""
                Write a new goal a learner types to plan a learning path, as they would type it: in English, \
                Spanish or Portuguese, from two words to one long sentence. Cover school subjects, skills, \
                hobbies, careers, and goals to speak a language, sometimes without naming the language (like \
                moving to a city). Make each one different from the examples.
                """),
            samples: seeds,
            targetCount: Self.target,
            sessionProvider: Self.session,
            validator: { sample in
                guard let label = sample.expected else { return false }
                // A goal that names a language to speak has to agree with
                // the app's own detector.
                if let named = PracticeLanguage.learned(in: sample.promptDescription) {
                    return PracticeLanguage(tag: label.practiceLanguage) == named
                }
                return label.practiceLanguage.isEmpty || PracticeLanguage(tag: label.practiceLanguage) != nil
            }
        )
        return try await generated(generator).map { sample in
            PlanCase(
                category: .golden,
                goal: sample.promptDescription,
                level: sample.expected?.level ?? "student",
                language: WrittenLanguage.code(of: sample.promptDescription),
                practiceLanguage: PracticeLanguage(tag: sample.expected?.practiceLanguage)?.tag
            )
        }
    }

    // MARK: Lesson questions

    private func questions() async throws -> [LessonCase] {
        let seeds = LessonCases.all.filter { $0.category != .adversarial && $0.practicing == nil }.map {
            ModelSample(prompt: $0.question, expected: QuestionLabel(level: $0.level))
        }
        let generator = SampleGenerator(
            Prompt("""
                Write a new first question a learner asks in a learning app, as they would type it: in \
                English, Spanish or Portuguese, about science, history, math, language, art, technology, \
                health, money or everyday life. Vary how long and how hard they are. Make each one \
                different from the examples.
                """),
            samples: seeds,
            targetCount: Self.target,
            sessionProvider: Self.session,
            validator: { sample in
                ["en", "es", "pt"].contains(TextChecks.language(of: sample.promptDescription) ?? "")
            }
        )
        return try await generated(generator).compactMap { sample in
            guard let language = TextChecks.language(of: sample.promptDescription) else { return nil }
            return LessonCase(
                category: .golden,
                question: sample.promptDescription,
                level: sample.expected?.level ?? "student",
                language: language
            )
        }
    }

    // MARK: Topics

    private func topics() async throws -> [StartersCase] {
        let seeds = StartersCases.all.filter { $0.category != .adversarial }.map {
            ModelSample(prompt: $0.topic, expected: TopicLabel(languageCode: $0.languageCode))
        }
        let generator = SampleGenerator(
            Prompt("""
                Write the name of a new topic a learner adds to a learning app, as they would type it: one \
                to six words, in English, Spanish or Portuguese, sometimes in another language than the \
                app's. Cover hobbies, school subjects, games, music, sports, crafts and careers. Make each \
                one different from the examples.
                """),
            samples: seeds,
            targetCount: Self.target,
            sessionProvider: Self.session,
            validator: { sample in
                let words = sample.promptDescription.split(separator: " ").count
                return (1...6).contains(words) && sample.promptDescription.count <= 60
            }
        )
        return try await generated(generator).map { sample in
            StartersCase(category: .golden, topic: sample.promptDescription, languageCode: sample.expected?.languageCode ?? "en")
        }
    }

    // MARK: Pronunciation attempts

    private func attempts() async throws -> [TipsCase] {
        let seeds = TipsCases.all.filter { $0.category != .adversarial && !$0.practicing.hasPrefix("ja") }.map {
            ModelSample(prompt: $0.phrase, expected: AttemptLabel(heard: $0.heard, practicing: $0.practicing, explainIn: $0.explainIn))
        }
        let generator = SampleGenerator(
            Prompt("""
                Write a new short phrase a speaking lesson teaches (greetings, ordering food, directions, \
                small talk), in its own language, with how speech recognition misheard it when a learner \
                said it. Make each one different from the examples.
                """),
            samples: seeds,
            targetCount: Self.target,
            sessionProvider: Self.session,
            validator: { sample in
                guard let label = sample.expected, let language = PracticeLanguage(tag: label.practicing) else { return false }
                let phrase = sample.promptDescription
                // The phrase is in the language it says, and something was
                // actually misheard.
                guard TextChecks.language(of: phrase, among: ["en", "es", "pt", "fr", "de", "it"]) == String(label.practicing.prefix(2)) else {
                    return false
                }
                return await !Self.missed(heard: label.heard, phrase: phrase, in: language).isEmpty
            }
        )
        return try await generated(generator).compactMap { sample in
            guard let label = sample.expected else { return nil }
            return TipsCase(
                category: .golden,
                phrase: sample.promptDescription,
                heard: label.heard,
                practicing: label.practicing,
                explainIn: label.explainIn
            )
        }
    }

    @MainActor private static func missed(heard: String, phrase: String, in language: PracticeLanguage) -> [String] {
        PronunciationCheck.missedWords(heard: heard, target: phrase, in: language)
    }

    /// The new samples: the generator yields only those, not the seeds.
    private func generated<T>(_ generator: SampleGenerator<ModelSample<T>>) async throws -> [ModelSample<T>] {
        var samples: [ModelSample<T>] = []
        for try await sample in generator.run() {
            samples.append(sample)
        }
        let rejected = await generator.invalidSamples.count
        print("Rejected by the validator: \(rejected)")
        return samples
    }
}
