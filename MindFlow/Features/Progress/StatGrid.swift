import SwiftUI

struct StatGrid: View {
    let snapshot: StudySnapshot
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // One column at the largest sizes, so labels keep their width.
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
        LazyVGrid(columns: columns, spacing: 12) {
            StatTile(symbol: "bubble.left.and.text.bubble.right", value: Text(snapshot.questionCount, format: .number), label: "Questions asked")
            StatTile(symbol: "graduationcap", value: Text(snapshot.lessonCount, format: .number), label: "Lessons")
            StatTile(symbol: "checklist", value: Text(snapshot.quizCount, format: .number), label: "Quizzes")
            StatTile(
                symbol: "scope",
                value: snapshot.quizAccuracy.map { Text($0, format: .percent.precision(.fractionLength(0))) } ?? Text(verbatim: "–"),
                label: "Quiz accuracy"
            )
            StatTile(symbol: "checkmark.seal", value: Text("\(snapshot.masteredCardCount) of \(snapshot.cardCount)"), label: "Cards mastered")
            StatTile(symbol: "rectangle.stack", value: Text(snapshot.dueCardCount, format: .number), label: "Cards due")
        }
    }
}
