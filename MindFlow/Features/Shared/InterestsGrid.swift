import SwiftUI

/// Every topic as a card to pick or unpick. Meant for a grouped background.
struct InterestsGrid: View {
    @Binding var selection: Set<String>

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 12)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(Topic.builtIns) { topic in
                TopicCard(topic: topic, isSelected: selection.contains(topic.id)) {
                    withAnimation(.snappy) {
                        if selection.contains(topic.id) {
                            selection.remove(topic.id)
                        } else {
                            selection.insert(topic.id)
                        }
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Symbol and checkmark on top, the name below with the card's full width,
/// so long names and large text wrap instead of truncating.
private struct TopicCard: View {
    let topic: Topic
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    Image(systemName: topic.symbol)
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(topic.color))
                        .frame(width: 44, height: 44)
                        .background(isSelected ? topic.color : topic.color.opacity(0.14), in: .circle)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(topic.color) : AnyShapeStyle(.quaternary))
                        .contentTransition(.symbolEffect(.replace))
                }
                Text(topic.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
            .overlay {
                RoundedRectangle(cornerRadius: 22)
                    .strokeBorder(topic.color, lineWidth: isSelected ? 2 : 0)
            }
            .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    @Previewable @State var selection: Set<String> = ["music", "food"]
    ScrollView {
        InterestsGrid(selection: $selection).padding()
    }
    .background(Color(.systemGroupedBackground))
}
