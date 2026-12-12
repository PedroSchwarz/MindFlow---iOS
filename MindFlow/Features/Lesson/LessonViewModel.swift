import Foundation
import Observation
import SwiftData

/// Writes answers for a conversation and stores them when they're complete.
@Observable
final class LessonViewModel {
    let conversation: Conversation

    /// The answer while it's written; `nil` when nothing is streaming.
    private(set) var streamingText: String?
    private(set) var streamingSource: AIProviderKind?
    private(set) var error: AIError?
    /// Bumped when an answer starts, to scroll to it.
    private(set) var answerStarted = 0

    private var task: Task<Void, Never>?

    /// In bytes, far beyond a real lesson: an answer this long has run away.
    static let maximumAnswerLength = 20_000

    init(conversation: Conversation) {
        self.conversation = conversation
    }

    var isGenerating: Bool { task != nil }

    var canQuiz: Bool {
        !isGenerating && conversation.orderedMessages.contains { $0.role == .model }
    }

    /// Answers the question left waiting, e.g. right after it was asked.
    func answerPendingQuestion(router: any AIProviderSource, context: ModelContext) {
        guard !isGenerating, conversation.pendingQuestion != nil else { return }
        generate(router: router, context: context)
    }

    func send(_ text: String, attachment: Attachment? = nil, router: any AIProviderSource, context: ModelContext) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || attachment != nil, !isGenerating else { return }
        let message = Message(role: .user, text: text)
        message.attachment = attachment
        message.conversation = conversation
        context.insert(message)
        QuestionLog.record(message, in: context)
        conversation.updatedAt = .now
        context.saveChanges()
        generate(router: router, context: context)
    }

    /// Returns once the answer being written is stored or has failed.
    func waitForAnswer() async {
        await task?.value
    }

    func cancel() {
        task?.cancel()
        task = nil
        streamingText = nil
    }

    /// A path lesson opens with its step's title as the question, like
    /// "Hallo sagen", which a model takes literally ("Hallo, Hallo"). The
    /// model gets a real request for the lesson instead; the title still
    /// heads the page.
    private func openingRequest(for message: Message) -> String? {
        guard let step = conversation.pathStep, message.role == .user, message.text == step.title else {
            return nil
        }
        let objective = step.objective.isEmpty ? "" : " Afterwards I want to be able to: \(step.objective)"
        return "Teach me the next lesson in my learning path, \"\(step.title)\".\(objective)"
    }

    private func generate(router: any AIProviderSource, context: ModelContext) {
        let messages = conversation.orderedMessages
        guard let question = messages.last, question.role == .user else { return }
        let history = messages.dropLast().enumerated().map { index, message in
            ChatTurn(
                role: message.role == .user ? .user : .model,
                text: index == 0 ? openingRequest(for: message) ?? message.textWithAttachment : message.textWithAttachment,
                attachment: message.attachment
            )
        }
        let isFollowUp = !history.isEmpty
        let inputLength = messages.reduce(0) { $0 + $1.textWithAttachment.count }
        let attachment = question.attachment
        // A file sent with nothing typed still needs a question.
        // Its opening heading becomes the conversation's title.
        let prompt = question.text.isEmpty
            ? (attachment?.kind == .pdf ? "Teach me what this document is about." : "Teach me about what's in this photo.")
                + " Start with a level-1 Markdown heading naming its subject in a few words."
            : (history.isEmpty ? openingRequest(for: question) : nil) ?? question.text

        let provider: any AIProvider
        do {
            provider = try router.provider(
                for: isFollowUp ? .followUp : .answer(conversation.mode),
                inputLength: inputLength,
                // A conversation about a picture keeps needing eyes on it.
                needsVision: messages.contains { $0.attachment?.needsVision == true }
            )
        } catch {
            self.error = error as? AIError ?? .network(error.localizedDescription)
            return
        }

        error = nil
        streamingText = ""
        streamingSource = provider.kind
        answerStarted += 1

        let instructions = Prompts.answer(
            conversation.mode,
            topic: conversation.topic,
            curriculum: conversation.pathStep?.curriculum,
            practicing: conversation.practiceLanguage,
            // A path explains in the language its goal was written in, even
            // when its step titles (the first question) are in another.
            explainIn: conversation.explanationLanguage,
            on: provider.kind
        )
        task = Task {
            defer { task = nil }
            do {
                var answer = ""
                var checkedLength = 0
                for try await partial in provider.streamText(
                    instructions: instructions,
                    history: Array(history),
                    prompt: Prompts.request(prompt, explainIn: conversation.explanationLanguage),
                    attachment: attachment
                ) {
                    answer = partial
                    // A model stuck repeating itself never stops on its own:
                    // keep the first copy and end the answer there. Checked
                    // every few hundred bytes, not on every token.
                    if partial.utf8.count - checkedLength >= 200 {
                        checkedLength = partial.utf8.count
                        if let cut = RepetitionGuard.trimmed(partial) {
                            answer = cut
                            break
                        }
                    }
                    if partial.utf8.count > Self.maximumAnswerLength {
                        break
                    }
                    streamingText = partial
                }
                answer = RepetitionGuard.repaired(answer)
                if let language = conversation.practiceLanguage {
                    answer = AnswerText.linkingBracketedPhrases(answer, in: language)
                }
                guard !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw AIError.emptyAnswer
                }
                let reply = Message(
                    role: .model,
                    text: answer.trimmingCharacters(in: .whitespacesAndNewlines),
                    source: provider.kind
                )
                reply.conversation = conversation
                context.insert(reply)
                conversation.updatedAt = .now
                conversation.takeTitle(from: reply.text)
                context.saveChanges()
            } catch is CancellationError {
                // Left the lesson: the question stays, ready to be answered.
            } catch {
                self.error = error as? AIError ?? .network(error.localizedDescription)
            }
            streamingText = nil
        }
    }
}
