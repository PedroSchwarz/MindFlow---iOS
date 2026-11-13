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

@Model
final class Message {
    #Index<Message>([\.roleRaw])

    var id: UUID = UUID()
    var roleRaw: String = MessageRole.user.rawValue
    var text: String = ""
    var createdAt: Date = Date.now
    /// Which model wrote an answer; `nil` for the learner's messages.
    var sourceRaw: String?
    var conversation: Conversation?

    /// A photo (JPEG) or PDF sent with a question, synced as an asset.
    @Attribute(.externalStorage) var attachmentData: Data?
    /// An `Attachment.Kind` raw value.
    var attachmentKindRaw: String?
    var attachmentName: String?
    /// Read from the file on the device when it was attached.
    var attachmentText: String?

    init(role: MessageRole, text: String, source: AIProviderKind? = nil) {
        self.roleRaw = role.rawValue
        self.text = text
        self.sourceRaw = source?.rawValue
    }

    var role: MessageRole { MessageRole(rawValue: roleRaw) ?? .user }

    var attachment: Attachment? {
        get {
            guard let attachmentData,
                  let kind = attachmentKindRaw.flatMap(Attachment.Kind.init(rawValue:))
            else { return nil }
            return Attachment(kind: kind, data: attachmentData, name: attachmentName ?? "", text: attachmentText ?? "")
        }
        set {
            attachmentData = newValue?.data
            attachmentKindRaw = newValue?.kind.rawValue
            attachmentName = newValue?.name
            attachmentText = newValue?.text
        }
    }

    /// The message as a model that can't see files gets it.
    var textWithAttachment: String {
        guard let attachment else { return text }
        return [text, attachment.describedText(limit: 2_000)].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }
    var source: AIProviderKind? { sourceRaw.flatMap(AIProviderKind.init(rawValue:)) }
}

enum MessageRole: String, Codable {
    case user, model
}
