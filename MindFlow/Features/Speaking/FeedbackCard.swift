import SwiftUI

/// How an attempt went: the rating, what was heard and what to fix.
struct FeedbackCard: View {
    let feedback: PronunciationFeedback

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconTile(symbol: symbol, color: color, size: 36)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(color)
            }
            Text(feedback.heard.isEmpty ? "No speech was heard." : "Heard: “\(feedback.heard)”")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ForEach(feedback.tips, id: \.self) { tip in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("•").foregroundStyle(color)
                    Text(tip).font(.subheadline)
                }
            }
        }
        .card(padding: 18, cornerRadius: Theme.Radius.medium)
        .accessibilityElement(children: .combine)
    }

    private var title: LocalizedStringKey {
        switch feedback.rating {
        case .good: "Sounds great"
        case .close: "Almost there"
        case .tryAgain: "Give it another try"
        }
    }

    private var symbol: String {
        switch feedback.rating {
        case .good: "checkmark.circle.fill"
        case .close: "chart.line.uptrend.xyaxis"
        case .tryAgain: "arrow.clockwise.circle.fill"
        }
    }

    private var color: Color {
        switch feedback.rating {
        case .good: .green
        case .close: .orange
        case .tryAgain: .red
        }
    }
}
