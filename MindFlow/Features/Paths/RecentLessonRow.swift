import SwiftUI

/// A lesson taken in a path, with where it sits: its step and its path.
struct RecentLessonRow: View {
    let conversation: Conversation
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var step: PathStep? { conversation.pathStep }
    private var tint: Color { step?.path?.topic?.color ?? .accentColor }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(step?.isPassed == true ? AnyShapeStyle(.green.opacity(0.18)) : AnyShapeStyle(tint.opacity(0.18)))
                if step?.isPassed == true {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.green)
                } else {
                    Text("\((step?.position ?? 0) + 1)")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(tint)
                }
            }
            .frame(width: 34 * dynamicTypeSize.iconScale, height: 34 * dynamicTypeSize.iconScale)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(conversation.title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                HStack(spacing: 4) {
                    if let path = step?.path {
                        Text(path.title)
                            .lineLimit(1)
                        Text("·").accessibilityHidden(true)
                    }
                    Text(conversation.updatedAt, format: .relative(presentation: .named))
                        .layoutPriority(1)
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityValue(step?.isPassed == true ? Text("Passed") : Text(""))
    }
}
