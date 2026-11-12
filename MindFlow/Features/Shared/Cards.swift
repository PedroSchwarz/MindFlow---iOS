import SwiftUI

// The app's surfaces: raised cards on the grouped background, as on Paths.

extension View {
    /// Pads the content and raises it as a card.
    func card(padding: CGFloat = 18, cornerRadius: CGFloat = 24) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: cornerRadius))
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
        background(Color(.systemGroupedBackground))
    }
}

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

/// A title above its content and a short note below, without a grouped
/// list's clipped section background.
struct CardSection<Content: View>: View {
    let title: LocalizedStringKey
    var footer: LocalizedStringKey?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
            content
            if let footer {
                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A list section's heading, styled like a card section's title.
struct CardListHeader: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title)
            .font(.title3.bold())
            .foregroundStyle(Color.primary)
            .textCase(nil)
            .padding(.top, 8)
            .padding(.bottom, 2)
    }
}
