import Foundation
import SwiftData

// CloudKit-backed SwiftData rules: no unique constraints, every property
// optional or defaulted, every relationship optional.

/// One lesson or quick question and its follow-ups.
@Model
final class Conversation {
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

    /// Messages oldest first.
    var orderedMessages: [Message] {
        (messages ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    /// The question still waiting for an answer, if the last message is one.
    var pendingQuestion: Message? {
        guard let last = orderedMessages.last, last.role == .user else { return nil }
        return last
    }
}

@Model
final class Message {
    var id: UUID = UUID()
    var roleRaw: String = MessageRole.user.rawValue
    var text: String = ""
    var createdAt: Date = Date.now
    /// Which model wrote an answer; `nil` for the learner's messages.
    var sourceRaw: String?
    var conversation: Conversation?

    init(role: MessageRole, text: String, source: AIProviderKind? = nil) {
        self.roleRaw = role.rawValue
        self.text = text
        self.sourceRaw = source?.rawValue
    }

    var role: MessageRole { MessageRole(rawValue: roleRaw) ?? .user }
    var source: AIProviderKind? { sourceRaw.flatMap(AIProviderKind.init(rawValue:)) }
}

enum MessageRole: String, Codable {
    case user, model
}
