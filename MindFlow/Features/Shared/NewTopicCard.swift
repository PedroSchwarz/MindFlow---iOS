import SwiftUI

struct NewTopicCard: View {
    let action: () -> Void
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: "plus")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.tint)
                    .frame(width: 44 * dynamicTypeSize.iconScale, height: 44 * dynamicTypeSize.iconScale)
                    .background(.tint.opacity(0.14), in: .circle)
                    .accessibilityHidden(true)
                Text("New topic")
                    .font(.headline)
                    .foregroundStyle(.tint)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .strokeBorder(.tint.opacity(contrast == .increased ? 1 : 0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            }
            .contentShape(.rect(cornerRadius: Theme.Radius.medium))
        }
        .buttonStyle(.plain)
    }
}
