import SwiftUI

/// A lesson's card that opens it, without the list's own disclosure
/// chevron beside the card's.
struct ConversationLink: View {
    let conversation: Conversation
    let zoom: Namespace.ID

    var body: some View {
        ZStack {
            NavigationLink(value: conversation) { EmptyView() }
                .opacity(0)
            ConversationCard(conversation: conversation)
        }
        .matchedTransitionSource(id: conversation.id, in: zoom)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
