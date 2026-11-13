import SwiftUI

/// The latest lessons taken in any path, so one is a tap away instead of
/// behind its path.
struct RecentLessonsSection: View {
    let lessons: [Conversation]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CardListHeader(title: "Recent lessons")
            VStack(spacing: 0) {
                ForEach(Array(lessons.enumerated()), id: \.element.id) { index, lesson in
                    if index > 0 {
                        Divider().padding(.leading, 48)
                    }
                    NavigationLink(value: PathsRoute.lesson(lesson)) {
                        RecentLessonRow(conversation: lesson)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .background(.surface, in: .rect(cornerRadius: Theme.Radius.medium))
        }
    }
}
