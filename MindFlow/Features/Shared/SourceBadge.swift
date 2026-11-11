import SwiftUI

/// Says where an answer was written, so the privacy story is visible.
struct SourceBadge: View {
    let source: AIProviderKind

    var body: some View {
        Label {
            Text(source == .onDevice ? "On device" : "Gemini")
        } icon: {
            Image(systemName: source == .onDevice ? "iphone" : "cloud")
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .labelStyle(.titleAndIcon)
        .accessibilityLabel(source == .onDevice ? Text("Written on this device") : Text("Written by Gemini in the cloud"))
    }
}

/// A recent conversation, as a card or a list row.
struct ConversationRow: View {
    let conversation: Conversation

    private var topic: Topic? { conversation.topic }
    private var tint: Color { topic?.color ?? .accentColor }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: topic?.symbol ?? conversation.mode.symbol)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(tint.opacity(0.12), in: .circle)

            VStack(alignment: .leading, spacing: 3) {
                Text(conversation.title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                HStack(spacing: 4) {
                    if let topic {
                        Text(topic.name)
                        Text("·")
                    }
                    Text(conversation.mode.shortLabel)
                    Text("·")
                    Text(conversation.updatedAt, format: .relative(presentation: .named))
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }
}
