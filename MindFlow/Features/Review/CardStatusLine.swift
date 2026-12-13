import SwiftUI

/// A small symbol and text, set tight.
struct CardStatusLine<Title: View>: View {
    let symbol: String
    let color: Color
    @ViewBuilder let title: Title

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .accessibilityHidden(true)
            title
        }
        .foregroundStyle(color)
    }
}
