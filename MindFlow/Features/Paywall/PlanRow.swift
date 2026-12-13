import StoreKit
import SwiftUI

struct PlanRow: View {
    let option: SubscriptionStoreControlStyleConfiguration.PickerOption
    let months: Int?
    let savings: Int?
    @Environment(\.colorSchemeContrast) private var contrast

    private var product: Product { option.subscription }

    /// What the plan costs a month, for plans longer than one.
    private var monthlyPrice: String? {
        guard let months, months > 1 else { return nil }
        return (product.price / Decimal(months)).formatted(product.priceFormatStyle)
    }

    private var periodPrice: LocalizedStringKey {
        switch months {
        case 1: "\(product.displayPrice) a month"
        case 12: "\(product.displayPrice) a year"
        default: "\(product.displayPrice)"
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: option.isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(option.isSelected ? AnyShapeStyle(.tint) : contrast == .increased ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tertiary))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                AdaptiveStack(spacing: 8) {
                    Text(product.displayName)
                        .font(.headline)
                    if let savings {
                        Text("Save \(savings.formatted(.percent))")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(.tint, in: .capsule)
                    }
                }
                Text(periodPrice)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if let monthlyPrice {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(monthlyPrice)
                        .font(.headline)
                    Text("a month")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy, value: option.isSelected)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(option.isSelected ? .isSelected : [])
    }
}
