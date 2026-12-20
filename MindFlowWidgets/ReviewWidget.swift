import SwiftUI
import WidgetKit

/// How many review cards are due, on the Home Screen and the Lock Screen.
struct ReviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SharedReviews.reviewKind, provider: ReviewProvider()) { entry in
            ReviewWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
                .tint(.accent)
                .widgetURL(SharedReviews.reviewURL)
        }
        .configurationDisplayName("Review")
        .description("See how many cards are ready to review.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct ReviewWidgetView: View {
    let entry: ReviewEntry
    @Environment(\.widgetFamily) private var family

    private var status: Text {
        entry.dueCount == 0
            ? Text("All caught up")
            : Text("^[\(entry.dueCount) card](inflect: true) to review")
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "rectangle.stack")
                        .font(.caption)
                    Text(entry.dueCount, format: .number)
                        .font(.title3.bold())
                        .minimumScaleFactor(0.6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(status)
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Label("Review", systemImage: "rectangle.stack")
                    .font(.headline)
                    .widgetAccentable()
                status
                nextDue
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            Label { status } icon: { Image(systemName: "rectangle.stack") }
        case .systemMedium:
            HStack(spacing: 16) {
                summary
                Link(destination: SharedReviews.askURL) {
                    AskTile()
                }
            }
        default:
            summary
        }
    }

    /// Under the big number, so it isn't repeated.
    private var countLabel: Text {
        switch entry.dueCount {
        case 0: Text("All caught up")
        case 1: Text("card to review")
        default: Text("cards to review")
        }
    }

    /// The count, big, with what comes next.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: entry.dueCount == 0 ? "checkmark.circle.fill" : "rectangle.stack.fill")
                .font(.title2)
                .foregroundStyle(.tint)
                .widgetAccentable()
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Text(entry.dueCount, format: .number)
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
                .minimumScaleFactor(0.5)
            countLabel
                .font(.subheadline.weight(.medium))
            nextDue
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// When nothing is due, when the next card is.
    @ViewBuilder private var nextDue: some View {
        if entry.dueCount == 0, let next = entry.nextDue {
            Text("Next in \(Text(next, style: .relative))")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

#Preview(as: .systemSmall) {
    ReviewWidget()
} timeline: {
    ReviewEntry.sample
    ReviewEntry(date: .now, dueCount: 0, nextDue: .now.addingTimeInterval(3 * 3600))
}

#Preview(as: .systemMedium) {
    ReviewWidget()
} timeline: {
    ReviewEntry.sample
}

#Preview(as: .accessoryRectangular) {
    ReviewWidget()
} timeline: {
    ReviewEntry.sample
}
