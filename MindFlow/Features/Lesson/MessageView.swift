import SwiftUI

struct MessageView: View {
    let message: Message
    let isFirst: Bool

    var body: some View {
        switch message.role {
        case .user where isFirst:
            VStack(alignment: .leading, spacing: 16) {
                if let attachment = message.attachment {
                    AttachmentPreview(attachment: attachment)
                }
                // A file sent alone shows the title the answer gave it.
                Text(message.text.isEmpty ? (message.conversation?.title ?? "") : message.text)
                    .font(.largeTitle.bold())
                    .fontDesign(.serif)
                    .textSelection(.enabled)
            }
        case .user:
            VStack(alignment: .trailing, spacing: 8) {
                if let attachment = message.attachment {
                    AttachmentPreview(attachment: attachment, maxHeight: 160)
                }
                if !message.text.isEmpty {
                    Text(message.text)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(.tint.opacity(0.14), in: .rect(cornerRadius: Theme.Radius.medium))
                        .textSelection(.enabled)
                }
            }
            .padding(.leading, 48)
            .frame(maxWidth: .infinity, alignment: .trailing)
        case .model:
            VStack(alignment: .leading, spacing: 12) {
                MarkdownView(text: message.text)
                if let source = message.source {
                    SourceBadge(source: source)
                }
            }
        }
    }
}
