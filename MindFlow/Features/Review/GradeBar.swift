import SwiftUI

/// The four grades, each with when the card would come back.
struct GradeBar: View {
    let schedule: CardSchedule
    let now: Date
    let onGrade: (ReviewGrade) -> Void
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            if dynamicTypeSize.isAccessibilitySize {
                // Two rows of two: four across would cut the words short.
                let grades = ReviewGrade.allCases
                let half = (grades.count + 1) / 2
                Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach([Array(grades.prefix(half)), Array(grades.dropFirst(half))], id: \.self) { row in
                        GridRow {
                            ForEach(row, id: \.self) { grade in button(for: grade) }
                        }
                    }
                }
            } else {
                HStack(spacing: 8) {
                    ForEach(ReviewGrade.allCases, id: \.self) { grade in button(for: grade) }
                }
            }
        }
    }

    private func button(for grade: ReviewGrade) -> some View {
        Button { onGrade(grade) } label: {
            VStack(spacing: 2) {
                Text(grade.title)
                    .font(.subheadline.weight(.semibold))
                Text(Self.interval(schedule.next(grade, now: now).dueAt.timeIntervalSince(now)))
                    .font(.caption)
                    .opacity(contrast == .increased ? 1 : 0.75)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.glass)
        .tint(grade.tint)
        .controlSize(.large)
        .accessibilityLabel(grade.title)
        .accessibilityHint(Text("Comes back in \(Self.interval(schedule.next(grade, now: now).dueAt.timeIntervalSince(now)))"))
    }

    static func interval(_ seconds: TimeInterval) -> String {
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 86_400 ? [.minutes, .hours] : [.days]
        return Duration.seconds(seconds.rounded())
            .formatted(.units(allowed: units, width: .abbreviated, maximumUnitCount: 1))
    }
}
