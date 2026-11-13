import SwiftUI

// The app's surfaces: raised cards on the grouped background, as on Paths.
extension View {
    /// Pads the content and raises it as a card.
    func card(padding: Double = Theme.Spacing.card, cornerRadius: Double = Theme.Radius.large) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.surface, in: .rect(cornerRadius: cornerRadius))
            .contentShape(.rect(cornerRadius: cornerRadius))
    }

    /// A list row that holds a card: no row background or separator, so the
    /// card keeps swipe actions without looking like a table cell.
    func cardRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
    }

    /// The background cards sit on.
    func cardBackground() -> some View {
        background(Color.canvas)
    }
}
