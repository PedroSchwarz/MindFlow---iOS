import SwiftUI

struct StreamingAnswer: View {
    let text: String
    let source: AIProviderKind?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if text.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(0..<4, id: \.self) { line in
                        Text(String(repeating: "placeholder ", count: line == 3 ? 4 : 9))
                    }
                }
                .redacted(reason: .placeholder)
                .phaseAnimator([0.35, 0.8]) { content, opacity in
                    content.opacity(opacity)
                } animation: { _ in .easeInOut(duration: 0.9) }
            } else {
                MarkdownView(text: text)
            }
            if let source {
                SourceBadge(source: source)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Answer being written")
    }
}
