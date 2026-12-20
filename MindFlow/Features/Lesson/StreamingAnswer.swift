import SwiftUI

struct StreamingAnswer: View {
    let text: String
    let source: AIProviderKind?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if text.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(0..<4, id: \.self) { line in
                        Text(String(repeating: "placeholder ", count: line == 3 ? 4 : 9))
                    }
                }
                .redacted(reason: .placeholder)
                .phaseAnimator(reduceMotion ? [0.6] : [0.35, 0.8]) { content, opacity in
                    content.opacity(opacity)
                } animation: { _ in .easeInOut(duration: 0.9) }
                .accessibilityHidden(true)
            } else {
                // New words fade in instead of popping, and new blocks
                // ease the answer taller.
                MarkdownView(text: text)
                    .contentTransition(.opacity)
                    .transition(.opacity)
            }
            if let source {
                SourceBadge(source: source)
            }
        }
        .animation(Theme.Motion.streaming, value: text)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Answer being written")
    }
}
