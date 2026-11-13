import SwiftUI

/// The cards still waiting, peeking out under the current one.
struct DeckLayers: View {
    let count: Int

    var body: some View {
        ZStack(alignment: .bottom) {
            ForEach((0..<max(count, 0)).reversed(), id: \.self) { index in
                let depth = CGFloat(index + 1)
                RoundedRectangle(cornerRadius: Theme.Radius.extraLarge)
                    .fill(Color.surface)
                    .opacity(1 - Double(depth) * 0.25)
                    .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
                    .padding(.horizontal, depth * 14)
                    .offset(y: depth * 10)
            }
        }
        .accessibilityHidden(true)
    }
}
