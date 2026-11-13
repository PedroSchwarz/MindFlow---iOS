import Foundation
import SwiftData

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
