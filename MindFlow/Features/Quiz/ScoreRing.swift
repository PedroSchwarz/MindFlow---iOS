import SwiftUI

/// The share of right answers as a ring, filling in when it appears.
struct ScoreRing: View {
    let ratio: Double
    let symbol: String
    @State private var shown = 0.0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .stroke(.tint.opacity(0.15), lineWidth: 12)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(.tint, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.tint)
                    .symbolEffect(.bounce, options: .nonRepeating)
                Text(ratio, format: .percent.precision(.fractionLength(0)))
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .monospacedDigit()
            }
        }
        .frame(width: 132 * dynamicTypeSize.iconScale, height: 132 * dynamicTypeSize.iconScale)
        .padding(.top, 4)
        .onAppear {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.9).delay(0.15)) { shown = max(ratio, 0.001) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(ratio, format: .percent.precision(.fractionLength(0))))
    }
}
