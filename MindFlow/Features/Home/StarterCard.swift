import SwiftUI

struct StarterCard: View {
    let starter: Starter

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: starter.topic.symbol)
                .font(.title3)
                .foregroundStyle(starter.topic.color)
                .accessibilityHidden(true)
            Text(starter.question)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        // A new question fades in over the old one, in place.
        .id(starter.id)
        .transition(.opacity)
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 112, maxHeight: .infinity, alignment: .topLeading)
        .background(.surface, in: .rect(cornerRadius: Theme.Radius.medium))
        .contentShape(.rect(cornerRadius: Theme.Radius.medium))
    }
}
