import SwiftUI

/// A lesson in a list: its question, then its topic and when it was last open.
struct WatchLessonRow: View {
    let conversation: Conversation

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(conversation.title)
                .font(.body.weight(.medium))
                .lineLimit(3)
            HStack(spacing: 4) {
                if let topic = conversation.topic {
                    Text(topic.name)
                        .foregroundStyle(topic.color)
                    Text(verbatim: "·").accessibilityHidden(true)
                }
                Text(conversation.updatedAt, format: .relative(presentation: .named))
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
    }
}
