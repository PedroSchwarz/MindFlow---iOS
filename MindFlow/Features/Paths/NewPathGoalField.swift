import SwiftUI

/// The goal, typed or picked from a few ideas while it's empty.
struct NewPathGoalField: View {
    @Bindable var model: NewPathModel
    var isFocused: FocusState<Bool>.Binding
    let onSubmit: () -> Void

    private struct Idea: Identifiable {
        let text: LocalizedStringResource
        let symbol: String
        var id: String { text.key }
    }

    private static let ideas: [Idea] = [
        Idea(text: "Understand how investing works", symbol: "chart.line.uptrend.xyaxis"),
        Idea(text: "Learn the basics of photography", symbol: "camera"),
        Idea(text: "Get comfortable with statistics", symbol: "function"),
        Idea(text: "Speak everyday Spanish", symbol: "bubble.left.and.text.bubble.right"),
        Idea(text: "Understand how the brain learns", symbol: "brain"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("What do you want to learn?", text: $model.goal, axis: .vertical)
                .font(.title3.weight(.medium))
                .lineLimit(2...5)
                .focused(isFocused)
                .submitLabel(.done)
                .onSubmit(onSubmit)
                .padding(18)
                .background(.surface, in: .rect(cornerRadius: Theme.Radius.medium))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.medium)
                        .strokeBorder(.tint, lineWidth: isFocused.wrappedValue ? 1.5 : 0)
                }
                .animation(Theme.Motion.quick, value: isFocused.wrappedValue)

            if model.trimmedGoal.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(Self.ideas) { idea in
                            Button {
                                model.goal = String(localized: idea.text)
                            } label: {
                                Label {
                                    Text(idea.text)
                                } icon: {
                                    Image(systemName: idea.symbol)
                                        .foregroundStyle(.tint)
                                }
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(.surface, in: .capsule)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.page)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -20)
                .scrollClipDisabled()
                .transition(.opacity)
            }
        }
    }
}
