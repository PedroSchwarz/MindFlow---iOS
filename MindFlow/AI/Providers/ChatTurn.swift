import Foundation

/// One earlier message, sent as context.
nonisolated struct ChatTurn: Sendable {
    enum Role: Sendable { case user, model }
    let role: Role
    /// With any attached file's text, for models that can't see it.
    let text: String
    /// Sent along to models that can see files.
    var attachment: Attachment? = nil
}
