import SwiftUI

struct StatTile: View {
    let symbol: String
    let value: Text
    let label: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            IconTile(symbol: symbol, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                value
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .contentTransition(.numericText())
                Text(label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .card(padding: 16, cornerRadius: Theme.Radius.medium)
        .accessibilityElement(children: .combine)
    }
}
