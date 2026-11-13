import SwiftUI

/// A lesson as a card, for lists of them.
struct ConversationCard: View {
    let conversation: Conversation

    var body: some View {
        HStack(spacing: 8) {
            ConversationRow(conversation: conversation)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .card(padding: 14, cornerRadius: Theme.Radius.medium)
    }
}
