import SwiftUI

/// Symbol and checkmark on top, the name below with the card's full width,
/// so long names and large text wrap instead of truncating.
struct TopicCard: View {
    let topic: Topic
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    Image(systemName: topic.symbol)
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(topic.color))
                        .frame(width: 44 * dynamicTypeSize.iconScale, height: 44 * dynamicTypeSize.iconScale)
                        .background(isSelected ? topic.color : topic.color.opacity(0.14), in: .circle)
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(topic.color) : contrast == .increased ? AnyShapeStyle(.secondary) : AnyShapeStyle(.quaternary))
                        .contentTransition(.symbolEffect(.replace))
                        .accessibilityHidden(true)
                }
                Text(topic.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.surface, in: .rect(cornerRadius: Theme.Radius.medium))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .strokeBorder(topic.color, lineWidth: isSelected ? 2 : 0)
            }
            .contentShape(.rect(cornerRadius: Theme.Radius.medium))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(topic.isCustom ? Text("Touch and hold to edit or delete") : Text(verbatim: ""))
    }
}
