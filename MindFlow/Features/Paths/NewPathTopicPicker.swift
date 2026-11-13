import SwiftUI

/// An optional topic, the learner's interests first.
struct NewPathTopicPicker: View {
    @Bindable var model: NewPathModel
    let topics: [Topic]

    var body: some View {
        CardSection(title: "Topic", footer: "Optional. Examples in each lesson come from it.") {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    TopicChip(title: "Any", symbol: "circle.dashed", color: .accentColor, isSelected: model.topicID == nil) {
                        withAnimation(.snappy) { model.topicID = nil }
                    }
                    ForEach(topics) { topic in
                        TopicChip(title: topic.name, symbol: topic.symbol, color: topic.color, isSelected: model.topicID == topic.id) {
                            withAnimation(.snappy) { model.topicID = topic.id }
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.page)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -20)
            .scrollClipDisabled()
        }
    }
}
