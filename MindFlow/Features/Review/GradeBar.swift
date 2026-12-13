import SwiftUI

/// The four grades, each with when the card would come back.
struct GradeBar: View {
    let schedule: CardSchedule
    let now: Date
    let onGrade: (ReviewGrade) -> Void

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(ReviewGrade.allCases, id: \.self) { grade in
                    Button { onGrade(grade) } label: {
                        VStack(spacing: 2) {
                            Text(grade.title)
                                .font(.subheadline.weight(.semibold))
                            Text(Self.interval(schedule.next(grade, now: now).dueAt.timeIntervalSince(now)))
                                .font(.caption)
                                .opacity(0.75)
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
            }
        }
    }

    static func interval(_ seconds: TimeInterval) -> String {
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 86_400 ? [.minutes, .hours] : [.days]
        return Duration.seconds(seconds.rounded())
            .formatted(.units(allowed: units, width: .abbreviated, maximumUnitCount: 1))
    }
}
