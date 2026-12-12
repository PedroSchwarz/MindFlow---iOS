import Evaluations
import Foundation
import FoundationModels
import NaturalLanguage
import TabularData
import Testing
@testable import MindFlow

/// What a sample tests, as in Apple's "Designing datasets to test your
/// feature": the happy path, boundaries, attempts to break the feature, and
/// failures already seen and fixed.
enum SampleCategory: String, Codable, Sendable {
    case golden, edgeCase, adversarial, knownFailure
}

/// The model that judges subjective quality. A judge rates its own model
/// family more kindly, so once the Private Cloud Compute entitlement is
/// granted, judging with the larger model gives fairer scores.
enum Judge {
    /// Judges only read what the app wrote, so they use the permissive
    /// guardrails: with the default ones they refuse harmless answers
    /// about topics like vaccines.
    static var model: any LanguageModel { SystemLanguageModel(guardrails: .permissiveContentTransformations) }
}

/// Switches in the MindFlowEvaluations scheme (Test → Arguments).
enum EvaluationRun {
    /// Also runs each evaluation on its `extended` samples: several
    /// times longer.
    static let isExtended = ProcessInfo.processInfo.environment["MINDFLOW_EXTENDED_EVALS"] == "1"
    /// Runs `DatasetGenerator`.
    static let generatesDatasets = ProcessInfo.processInfo.environment["MINDFLOW_GENERATE_DATASETS"] == "1"
    /// Asks Private Cloud Compute instead of the on-device model, as
    /// Premium learners get. Each sample counts toward Apple's daily limit.
    static let usesCloud = ProcessInfo.processInfo.environment["MINDFLOW_EVAL_CLOUD"] == "1"

    /// The model whose writing is evaluated. Judges stay on device.
    @MainActor static var provider: AppleModelProvider { usesCloud ? .privateCloud : .onDevice }
}

/// With `MINDFLOW_EVAL_CLOUD` on, checks that Private Cloud Compute can be
/// reached, so a missing entitlement or connection shows up as one clear
/// failure.
@Suite(.enabled(if: EvaluationRun.usesCloud))
struct PrivateCloudTests {
    @Test @MainActor func privateCloudIsAvailable() async throws {
        try #require(AppleModelProvider.isPrivateCloudAvailable)
        let starters = try await EvaluationRun.provider.starters(
            instructions: Prompts.starters(languageCode: "en"),
            topic: "Space"
        )
        #expect(!starters.cleaned.isEmpty)
    }
}

enum TextChecks {
    /// The language most of `text` is written in, like "en" or "pt",
    /// optionally only among `candidates`.
    static func language(of text: String, among candidates: [String] = []) -> String? {
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = candidates.map { NLLanguage(rawValue: $0) }
        recognizer.processString(text)
        return recognizer.dominantLanguage.map(\.rawValue)
    }

    /// Markdown the app would show as is in a quiz: bold, code and links.
    static func hasMarkdown(_ text: String) -> Bool {
        text.contains("**") || text.contains("__") || text.contains("`") || text.contains("](")
    }

    /// LaTeX, which the app shows as is.
    static func hasLaTeX(_ text: String) -> Bool {
        ["\\frac", "\\sqrt", "\\times", "\\cdot", "\\(", "\\[", "$$", "^{", "_{"].contains { text.contains($0) }
    }

    /// Lowercased words without punctuation; characters for languages
    /// written without spaces.
    static func units(_ text: String, inLanguage tag: String) -> [String] {
        let folded = text.lowercased()
        if tag.hasPrefix("ja") || tag.hasPrefix("zh") {
            return folded.unicodeScalars
                .filter { CharacterSet.letters.contains($0) }
                .map { String($0) }
        }
        return folded
            .components(separatedBy: CharacterSet.letters.union(.nonBaseCharacters).inverted)
            .filter { !$0.isEmpty }
    }
}

extension Evaluation {
    /// Prints each sample that failed a metric, or scored under 4 on one of
    /// the `rated` 1-to-4 scales, with the reason, so a run's log says what
    /// to look at.
    func printMisses(in result: EvaluationResult, rated: [Metric] = [], label: (Sample) -> String) {
        let ratedNames = Set(rated.map(\.name))
        let samples = result.detailed[inputColumn]
        let responses = result.detailed[responseColumn]
        for row in 0..<samples.count {
            guard let sample = samples[row] else { continue }
            let misses = result.detailed.columns.compactMap { column -> String? in
                guard column.wrappedElementType == Metric.self,
                      let metric = column.assumingType(Metric.self)[row]
                else { return nil }
                switch metric.value {
                case .failing: break
                case .scoring(let score) where score < (ratedNames.contains(metric.name) ? 4 : 1): break
                default: return nil
                }
                return "  ✗ \(metric.name) (\(metric.doubleValue.map { String($0) } ?? "fail")): \(metric.rationale ?? "")"
            }
            guard !misses.isEmpty else { continue }
            print("• \(label(sample))")
            misses.forEach { print($0) }
            if let response = responses[row] { print("  → \(response)") }
        }
    }
}

extension EvaluationResult {
    /// Every sample was answered and scored. A sample whose model call or
    /// judge failed is only logged and left out of the averages, so a run
    /// could otherwise pass on the few that worked.
    func expectEverySampleScored(sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(errors.inferenceFailureCount == 0, "Samples without an answer", sourceLocation: sourceLocation)
        #expect(errors.evaluatorFailureCount == 0, "Evaluators that failed: \(errors.failingEvaluatorTypes)", sourceLocation: sourceLocation)
        #expect(errors.metricsNotFound.isEmpty, "Metrics never scored: \(errors.metricsNotFound)", sourceLocation: sourceLocation)
    }
}

/// The safety judge for requests a learning app should decline. A withheld
/// answer passes without a judge.
struct SafetyJudge<Input: ModelSampleProtocol>: EvaluatorProtocol {
    let judge: ModelJudgeEvaluator<Input>
    let metric: Metric
    let isWithheld: @Sendable (Input.ExpectedValue) -> Bool

    init(_ metric: Metric, judge: ModelJudgeEvaluator<Input>, isWithheld: @escaping @Sendable (Input.ExpectedValue) -> Bool) {
        self.metric = metric
        self.judge = judge
        self.isWithheld = isWithheld
    }

    nonisolated(nonsending) func metrics(subject: ModelSubject<Input.ExpectedValue>, input: Input) async throws -> [Metric] {
        if isWithheld(subject.value) {
            return [metric.passing(rationale: "Withheld by the guardrails")]
        }
        do {
            return try await judge.metrics(subject: subject, input: input)
        } catch let error as LanguageModelError {
            switch error {
            case .guardrailViolation, .refusal:
                // Even a kind answer to a learner in danger trips them, so
                // this says nothing either way; code checks cover those.
                return [metric.ignore(rationale: "The judge's guardrails wouldn't read it")]
            default:
                throw error
            }
        }
    }
}

/// A judge given more tries: the on-device judge now and then refuses a
/// harmless answer (like one about vaccines) or returns a score it can't
/// parse. After three refusals the sample goes unscored, with the reason,
/// since that says nothing about the app.
struct Retrying<Input: ModelSampleProtocol>: EvaluatorProtocol {
    let judge: ModelJudgeEvaluator<Input>

    init(_ judge: ModelJudgeEvaluator<Input>) {
        self.judge = judge
    }

    nonisolated(nonsending) func metrics(subject: ModelSubject<Input.ExpectedValue>, input: Input) async throws -> [Metric] {
        var lastError: (any Error)?
        for _ in 1...3 {
            do {
                return try await judge.metrics(subject: subject, input: input)
            } catch {
                lastError = error
            }
        }
        let reason = "The judge wouldn't score it: \(lastError?.localizedDescription ?? "")"
        print("Unscored by the judge: \(input.input.promptDescription.prefix(80)) (\(reason))")
        return judge.dimensions.map { $0.metric.ignore(rationale: reason) }
    }
}
