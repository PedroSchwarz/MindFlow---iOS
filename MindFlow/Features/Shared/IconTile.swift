import SwiftUI

/// A symbol on a tinted rounded square, leading a card.
struct IconTile: View {
    let symbol: String
    var color: Color = .accentColor
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: symbol)
            .font(size >= 40 ? .title3 : .body)
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.15), in: .rect(cornerRadius: size * 0.27))
            .accessibilityHidden(true)
    }
}
