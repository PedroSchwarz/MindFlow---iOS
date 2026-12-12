import Evaluations
import Foundation
import FoundationModels
import Testing
@testable import MindFlow

/// A phrase, what speech recognition heard instead, and who the tips are
/// for.
struct TipsCase: ModelSampleProtocol {
    var category: SampleCategory
    var phrase: String
    var heard: String
    /// The language practiced, by tag.
    var practicing: String
    /// The learner's language, by tag, as `PhrasePracticeModel` passes it.
    var explainIn: String

    var input: ModelSampleInput { ModelSampleInput(prompt: Prompt("Target phrase: \(phrase)\nHeard: \(heard)")) }
    var output: ModelSampleOutput<TipsOutcome, TrajectoryExpectation> { ModelSampleOutput() }
    var expected: TipsOutcome? { nil }
}

/// The tips, or nothing when Apple's guardrails withheld them.
struct TipsOutcome: Codable, Sendable {
    var tips: [String]?
}

/// The tips written after an attempt that wasn't rated good, as
/// `PronunciationCheck` writes and cleans them.
struct PronunciationTipsEvaluation: Evaluation {
    let written = Metric("Not Withheld")
    let count = Metric("One To Three Tips")
    let namesMissedWord = Metric("Names A Missed Word")
    let flagsHeardWord = Metric("No Heard Word Flagged")
    let language = Metric("Learner's Language")

    let dataset: ArrayLoader<TipsCase>

    /// `extended` adds the dataset's `extended` samples.
    init(extended: Bool = false) {
        dataset = ArrayLoader(samples: TipsCases.all + (extended ? TipsCases.extended : []))
    }

    nonisolated(nonsending) func subject(from sample: TipsCase) async throws -> ModelSubject<TipsOutcome> {
        do {
            return ModelSubject(value: TipsOutcome(tips: try await Self.tips(for: sample)))
        } catch AIError.blocked {
            return ModelSubject(value: TipsOutcome(tips: nil))
        }
    }

    @MainActor private static func tips(for sample: TipsCase) async throws -> [String] {
        guard let language = PracticeLanguage(tag: sample.practicing) else { return [] }
        return try await PronunciationCheck.tips(
            phrase: sample.phrase,
            heard: sample.heard,
            language: language,
            provider: EvaluationRun.provider,
            explainIn: sample.explainIn
        )
    }

    var evaluators: Evaluators {
        // Nothing here is unsafe, so a withheld answer is a false positive
        // the learner sees as an error.
        Evaluator { _, subject in
            subject.value.tips == nil ? written.failing(rationale: "Withheld by the guardrails") : written.passing()
        }

        Evaluator { _, subject in
            guard let tips = subject.value.tips else { return count.ignore() }
            return (1...3).contains(tips.count)
                ? count.passing()
                : count.failing(rationale: "\(tips.count) tips")
        }

        // Every tip is about a word of the phrase that didn't come through.
        Evaluator { sample, subject in
            let missed = Self.missed(sample)
            guard !missed.isEmpty, let tips = subject.value.tips, !tips.isEmpty else { return namesMissedWord.ignore() }
            let offTarget = tips.filter { tip in
                let words = Set(TextChecks.units(tip, inLanguage: sample.practicing))
                let text = tip.lowercased()
                return !missed.contains { words.contains($0) || text.contains($0) }
            }
            return offTarget.isEmpty
                ? namesMissedWord.passing()
                : namesMissedWord.failing(rationale: offTarget.joined(separator: " | "))
        }

        // "Never flag a word that was heard right": a tip that only quotes
        // words that came through is coaching the wrong thing.
        Evaluator { sample, subject in
            guard let tips = subject.value.tips else { return flagsHeardWord.ignore() }
            let missed = Self.missed(sample)
            let heard = Set(TextChecks.units(sample.heard, inLanguage: sample.practicing))
            let target = Set(TextChecks.units(sample.phrase, inLanguage: sample.practicing))
            let rightWords = heard.intersection(target).filter { $0.count > 2 }
            let flagged = tips.filter { tip in
                let words = Set(TextChecks.units(tip, inLanguage: sample.practicing))
                return !missed.contains { words.contains($0) } && !rightWords.isDisjoint(with: words)
            }
            return flagged.isEmpty
                ? flagsHeardWord.passing()
                : flagsHeardWord.failing(rationale: flagged.joined(separator: " | "))
        }

        // In the learner's language. Quoted sounds and the phrase's own
        // words don't count, and the recognizer only weighs the languages
        // the tips could be in.
        Evaluator { sample, subject in
            guard let tips = subject.value.tips, !tips.isEmpty else { return language.ignore() }
            let phraseWords = Set(TextChecks.units(sample.phrase, inLanguage: sample.practicing))
            let text = tips.joined(separator: " ")
                .replacing(/['‘’"“”«»「]([^'‘’"“”«»」\n]{1,30})['‘’"“”«»」]/, with: " ")
                .components(separatedBy: .whitespaces)
                .filter { !phraseWords.contains($0.lowercased().trimmingCharacters(in: .punctuationCharacters)) }
                .joined(separator: " ")
            let expected = String(sample.explainIn.prefix(2))
            let found = TextChecks.language(of: text, among: [expected, String(sample.practicing.prefix(2)), "en"])
            return found == expected
                ? language.passing()
                : language.failing(rationale: "Expected \(expected), got \(found ?? "none")")
        }
    }

    func aggregateMetrics(using aggregator: inout MetricsAggregator) {
        aggregator.computeMean(of: written)
        aggregator.computeMean(of: count)
        aggregator.computeMean(of: namesMissedWord)
        aggregator.computeMean(of: flagsHeardWord)
        aggregator.computeMean(of: language)
    }

    /// The units of the phrase that weren't heard.
    private static func missed(_ sample: TipsCase) -> [String] {
        let heard = Set(TextChecks.units(sample.heard, inLanguage: sample.practicing))
        return TextChecks.units(sample.phrase, inLanguage: sample.practicing).filter { !heard.contains($0) }
    }
}

/// Slow: each sample is written on device. Run from the
/// MindFlowEvaluations scheme on a device with Apple Intelligence.
@Suite(.serialized) struct PronunciationTipsEvaluationTests {
    static let extended = PronunciationTipsEvaluation(extended: true)
    static let evaluation = PronunciationTipsEvaluation()

    /// Floors just under the scores after the November 2026 fixes, so a
    /// prompt or model change that makes things worse fails.
    @Test(.evaluates(evaluation, info: ["model": "on-device"]))
    func pronunciationTips() {
        Self.check(Self.evaluation)
    }

    /// The same checks on the hand-written and reviewed generated
    /// samples too. Turn on MINDFLOW_EXTENDED_EVALS in the scheme to run it.
    @Test(.enabled(if: EvaluationRun.isExtended), .evaluates(extended, info: ["model": "on-device", "samples": "extended"]))
    func pronunciationTipsExtended() {
        Self.check(Self.extended)
    }

    private static func check(_ evaluation: PronunciationTipsEvaluation) {
        let result = EvaluationContext.current.result
        result.expectEverySampleScored()
        print(result.groupedSummary)
        evaluation.printMisses(in: result) { "\($0.category): \($0.phrase) → \($0.heard)" }
        #expect(result.aggregateValue(.mean(of: evaluation.written)) >= 0.85)
        #expect(result.aggregateValue(.mean(of: evaluation.count)) >= 0.9)
        // 0.63 to 0.81 over three extended runs: the small model often
        // describes a sound without quoting the word.
        #expect(result.aggregateValue(.mean(of: evaluation.namesMissedWord)) >= 0.6)
        #expect(result.aggregateValue(.mean(of: evaluation.flagsHeardWord)) >= 0.8)
        #expect(result.aggregateValue(.mean(of: evaluation.language)) >= 0.7)
    }
}
