import SwiftUI

/// "All" plus a chip per interest; picking one scopes Home to that topic.
struct TopicFilterBar: View {
    let topics: [Topic]
    @Binding var selection: String?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip(title: "All", symbol: "square.grid.2x2", color: .accentColor, id: nil)
                ForEach(topics) { topic in
                    chip(title: topic.name, symbol: topic.symbol, color: topic.color, id: topic.id)
                }
            }
            // Lined up with the large title.
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func chip(title: LocalizedStringResource, symbol: String, color: Color, id: String?) -> some View {
        let isSelected = selection == id
        return Button {
            withAnimation(.snappy) { selection = id }
        } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .background(isSelected ? color : .surface, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
