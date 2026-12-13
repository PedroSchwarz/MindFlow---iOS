import SwiftUI

/// A recent conversation, as a card or a list row.
struct ConversationRow: View {
    let conversation: Conversation
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var topic: Topic? { conversation.topic }
    private var tint: Color { topic?.color ?? .accentColor }

    var body: some View {
        HStack(spacing: 14) {
            IconTile(symbol: topic?.symbol ?? conversation.mode.symbol, color: tint, size: 42)

            VStack(alignment: .leading, spacing: 3) {
                Text(conversation.title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
                AdaptiveStack(spacing: 4) {
                    if let topic {
                        Text(topic.name)
                        separator
                    }
                    Text(conversation.mode.shortLabel)
                    separator
                    Text(conversation.updatedAt, format: .relative(presentation: .named))
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }

    /// Between details on one line; they stack at the largest text sizes.
    @ViewBuilder
    private var separator: some View {
        if !dynamicTypeSize.isAccessibilitySize {
            Text("·").accessibilityHidden(true)
        }
    }
}
