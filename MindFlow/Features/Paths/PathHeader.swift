import SwiftUI

/// The path's topic, level and title, what it covers, and how far along
/// it is.
struct PathHeader: View {
    let path: LearningPath

    private var tint: Color { path.topic?.color ?? .accentColor }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                IconTile(symbol: path.topic?.symbol ?? "map", color: tint, size: 52)
                VStack(alignment: .leading, spacing: 4) {
                    AdaptiveStack(spacing: 6) {
                        if let topic = path.topic {
                            PathTag(title: Text(topic.name), symbol: nil, color: tint)
                        }
                        PathTag(title: Text(path.level.shortLabel), symbol: path.level.symbol, color: .secondary)
                        if let language = path.practiceLanguage {
                            PathTag(title: Text(verbatim: language.nativeName), symbol: "waveform", color: .secondary)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(path.title)
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
                if !path.summary.isEmpty {
                    Text(path.summary)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                StepTrack(path: path, height: 8)
                HStack {
                    if path.isComplete {
                        Label("Complete", systemImage: "flag.checkered")
                            .foregroundStyle(.green)
                    } else {
                        Text(path.progress, format: .percent.precision(.fractionLength(0)))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(path.passedCount) of \(path.steps?.count ?? 0)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
                .font(.footnote.weight(.medium))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(path.passedCount) of \(path.steps?.count ?? 0) steps passed")
        }
        .card(padding: 20, cornerRadius: Theme.Radius.extraLarge)
    }
}
