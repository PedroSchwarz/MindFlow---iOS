import SwiftUI

struct QuizOptionButton: View {
    enum State { case idle, correct, wrong, dimmed }

    let text: String
    let letter: String
    let state: State
    let action: () -> Void
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Text(verbatim: letter)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(state == .correct ? .green : state == .wrong ? .red : .accentColor)
                    .frame(width: 30 * dynamicTypeSize.iconScale, height: 30 * dynamicTypeSize.iconScale)
                    .background(badge, in: .rect(cornerRadius: 9))
                    .accessibilityHidden(true)
                Text(text)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let symbol {
                    Image(systemName: symbol)
                        .font(.title3)
                        .symbolEffect(.bounce, value: state)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .foregroundStyle(foreground)
            .background(background, in: .rect(cornerRadius: Theme.Radius.medium))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .strokeBorder(border, lineWidth: 1.5)
            }
            .opacity(state == .dimmed ? (contrast == .increased ? 0.8 : 0.55) : 1)
        }
        .buttonStyle(.plain)
        .disabled(state != .idle)
        .accessibilityValue(accessibilityValue)
    }

    private var symbol: String? {
        switch state {
        case .correct: "checkmark.circle.fill"
        case .wrong: "xmark.circle.fill"
        default: nil
        }
    }

    private var foreground: Color {
        switch state {
        case .correct: .green
        case .wrong: .red
        default: .primary
        }
    }

    private var background: AnyShapeStyle {
        switch state {
        case .correct: AnyShapeStyle(.green.opacity(0.12))
        case .wrong: AnyShapeStyle(.red.opacity(0.12))
        default: AnyShapeStyle(Color.surface)
        }
    }

    private var badge: Color {
        switch state {
        case .correct: .green.opacity(0.15)
        case .wrong: .red.opacity(0.15)
        default: .accentColor.opacity(0.12)
        }
    }

    private var border: Color {
        switch state {
        case .correct: .green.opacity(0.6)
        case .wrong: .red.opacity(0.6)
        default: .clear
        }
    }

    private var accessibilityValue: Text {
        switch state {
        case .correct: Text("Correct answer")
        case .wrong: Text("Your answer, incorrect")
        default: Text(verbatim: "")
        }
    }
}
