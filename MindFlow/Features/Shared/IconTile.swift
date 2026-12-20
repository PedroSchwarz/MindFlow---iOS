import SwiftUI

/// A symbol on a tinted rounded square, leading a card.
struct IconTile: View {
    let symbol: String
    var color: Color = .accentColor
    var size: CGFloat = 44
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let size = self.size * dynamicTypeSize.iconScale
        Image(systemName: symbol)
            .font(size >= 40 ? .title3 : .body)
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.15), in: .rect(cornerRadius: size * 0.27))
            .accessibilityHidden(true)
    }
}
