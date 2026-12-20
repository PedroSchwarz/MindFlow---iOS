import SwiftUI
import WidgetKit

/// Opens MindFlow ready to type a question.
struct AskWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SharedReviews.askKind, provider: AskProvider()) { _ in
            AskWidgetView()
                .containerBackground(.fill.tertiary, for: .widget)
                .tint(.accent)
                .widgetURL(SharedReviews.askURL)
        }
        .configurationDisplayName("Ask")
        .description("Start a new lesson with a question.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

/// Nothing changes, so one entry for good.
struct AskProvider: TimelineProvider {
    func placeholder(in context: Context) -> AskEntry { AskEntry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (AskEntry) -> Void) {
        completion(AskEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AskEntry>) -> Void) {
        completion(Timeline(entries: [AskEntry(date: .now)], policy: .never))
    }
}

struct AskEntry: TimelineEntry {
    let date: Date
}

struct AskWidgetView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "sparkles")
                    .font(.title2)
            }
            .accessibilityLabel("Ask MindFlow")
        default:
            AskTile()
        }
    }
}

/// A prompt and a field to tap, like Home's question bar.
struct AskTile: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "sparkles")
                .font(.title2)
                .foregroundStyle(.tint)
                .widgetAccentable()
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Text("What do you want to learn?")
                .font(.headline)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
            Label("Ask", systemImage: "arrow.up")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(.tint, in: .capsule)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#Preview(as: .systemSmall) {
    AskWidget()
} timeline: {
    AskEntry(date: .now)
}
