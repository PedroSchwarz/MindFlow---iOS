import SwiftUI

struct TopicBars: View {
    let byTopic: [(topic: Topic, count: Int)]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("By topic")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if byTopic.isEmpty {
                Text("Lessons on a topic show up here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                let most = Double(byTopic.first?.count ?? 1)
                ForEach(byTopic, id: \.topic) { topic, count in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            HStack(spacing: 10) {
                                IconTile(symbol: topic.symbol, color: topic.color, size: 28)
                                Text(topic.name)
                            }
                            .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(count, format: .number)
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        // Most first: the first bar is full.
                        ProgressView(value: Double(count) / most)
                            .tint(topic.color)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .card(padding: 20)
    }
}
