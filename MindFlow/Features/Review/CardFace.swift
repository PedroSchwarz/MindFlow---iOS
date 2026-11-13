import SwiftUI

struct CardFace: View {
    let card: ReviewCard
    let isRevealed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                if let topic = card.topic {
                    IconTile(symbol: topic.symbol, color: topic.color, size: 32)
                    Text(topic.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(topic.color)
                }
                Spacer(minLength: 8)
                CardStatusTag(card: card)
            }

            Text(card.front)
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)

            if isRevealed {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Answer", systemImage: "lightbulb.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                    MarkdownView(text: card.back)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.inset, in: .rect(cornerRadius: Theme.Radius.medium))
                .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "hand.tap.fill")
                        .font(.title2)
                        .foregroundStyle(.tint)
                        .symbolEffect(.pulse, options: .repeating)
                    Text("Recall the answer, then tap to check.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 140)
                .background {
                    RoundedRectangle(cornerRadius: Theme.Radius.medium)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        .foregroundStyle(.quaternary)
                }
                .transition(.opacity)
            }
        }
        .card(padding: 22, cornerRadius: Theme.Radius.extraLarge)
        .accessibilityElement(children: .contain)
        .accessibilityHint(isRevealed ? "" : "Double-tap to show the answer")
    }
}
