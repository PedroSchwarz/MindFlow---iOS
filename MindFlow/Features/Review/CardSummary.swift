import SwiftUI

/// A card in the list: its topic, question and when it comes back.
struct CardSummary: View {
    let card: ReviewCard
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            IconTile(symbol: card.topic?.symbol ?? "rectangle.stack", color: card.topic?.color ?? .accentColor, size: 42)
            VStack(alignment: .leading, spacing: 6) {
                Text(card.front)
                    .font(.body.weight(.medium))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
                status
                    .font(.caption.weight(.medium))
            }
            Spacer(minLength: 0)
        }
        .card(padding: 14, cornerRadius: Theme.Radius.medium)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var status: some View {
        if card.schedule.isMastered {
            CardStatusLine(symbol: "checkmark.seal.fill", color: .green) { Text("Mastered") }
        } else if card.schedule.isDue(.now) {
            CardStatusLine(symbol: "clock.fill", color: .orange) { Text("Due now") }
        } else {
            CardStatusLine(symbol: "calendar", color: .secondary) {
                Text("Due \(card.dueAt, format: .relative(presentation: .named))")
            }
        }
    }
}
