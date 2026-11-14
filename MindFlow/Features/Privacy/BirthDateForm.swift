import SwiftUI

/// Asks for a birth month and year, with nothing picked to begin with, so
/// the answer isn't nudged either way. The day isn't needed.
struct BirthDateForm: View {
    let onContinue: (_ month: Int, _ year: Int) -> Void

    @State private var month: Int?
    @State private var year: Int?

    private var years: [Int] {
        let current = Calendar.current.component(.year, from: .now)
        return Array((current - 100)...current).reversed()
    }

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Image(systemName: "person.crop.circle.badge.questionmark")
                        .font(.largeTitle)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text("When were you born?")
                        .font(.title.bold())
                    Text("Cloud AI is only for adults. Your answer stays on this device.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 8, trailing: 4))
                .listRowBackground(Color.clear)
            }
            Section {
                Picker("Month", selection: $month) {
                    Text("Choose").tag(Int?.none)
                    ForEach(1...12, id: \.self) { month in
                        Text(Calendar.current.monthSymbols[month - 1]).tag(Int?.some(month))
                    }
                }
                Picker("Year", selection: $year) {
                    Text("Choose").tag(Int?.none)
                    ForEach(years, id: \.self) { year in
                        Text(year, format: .number.grouping(.never)).tag(Int?.some(year))
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .safeAreaBar(edge: .bottom) {
            Button {
                if let month, let year { onContinue(month, year) }
            } label: {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .disabled(month == nil || year == nil)
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.bottom, 8)
        }
    }
}

#Preview {
    BirthDateForm { _, _ in }
}
