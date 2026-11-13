import SwiftUI

struct ResultStat: View {
    let symbol: String
    let color: Color
    let value: Int
    let label: LocalizedStringKey

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol, color: color, size: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(value, format: .number)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                Text(label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .card(padding: 14, cornerRadius: Theme.Radius.medium)
        .accessibilityElement(children: .combine)
    }
}
