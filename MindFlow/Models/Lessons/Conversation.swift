import Foundation
import SwiftData

// CloudKit-backed SwiftData rules: no unique constraints, every property
// optional or defaulted, every relationship optional.

/// One lesson or quick question and its follow-ups.
@Model
final class Conversation {
    #Index<Conversation>([\.updatedAt])

    var id: UUID = UUID()
    /// The first question, used as the conversation's title.
    var title: String = ""
    /// A `LessonMode` raw value.
    var modeRaw: String = LessonMode.quick.rawValue
    /// The `Topic` it's about; `nil` when asked without one.
    var interestID: String?
    var createdAt: Date = Date.now
    /// Bumped by every new message, to sort by recent activity.
    var updatedAt: Date = Date.now
    /// Started from a file with no question: the title is a placeholder
    /// until the first answer names it.
    var isUntitled: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \Message.conversation)
    var messages: [Message]? = []
    /// The learning path step this is the lesson for, if any.
    var pathStep: PathStep?

    init(title: String, mode: LessonMode, topic: Topic? = nil) {
        self.title = title
        self.modeRaw = mode.rawValue
        self.interestID = topic?.id
    }

    var mode: LessonMode { LessonMode(rawValue: modeRaw) ?? .quick }

    var topic: Topic? { Topic.find(interestID) }

    /// The language its path practices speaking, if it's a path lesson.
    var practiceLanguage: PracticeLanguage? { pathStep?.path?.practiceLanguage }

    /// In a path, the language its goal was written in, which its lessons
    /// and quizzes explain in even when they teach another language.
    var explanationLanguage: String? {
        pathStep?.path.map { WrittenLanguage.name(of: $0.goal) }
    }

    /// Messages oldest first.
    var orderedMessages: [Message] {
        (messages ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    /// Names an untitled conversation after its first answer: the first
    /// heading, or else its first sentence, kept short.
    func takeTitle(from answer: String) {
        guard isUntitled else { return }
        let lines = answer.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let heading = lines.first { $0.hasPrefix("#") }.map { $0.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces) }
        let sentence = lines.first.map { line in
            String(line.prefix { !".!?".contains($0) })
        }
        let raw = (heading ?? sentence ?? "")
            .replacingOccurrences(of: "*", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        title = raw.count > 60 ? String(raw.prefix(59)).trimmingCharacters(in: .whitespaces) + "…" : raw
        isUntitled = false
    }

    /// The question still waiting for an answer, if the last message is one.
    var pendingQuestion: Message? {
        guard let last = orderedMessages.last, last.role == .user else { return nil }
        return last
    }
}
