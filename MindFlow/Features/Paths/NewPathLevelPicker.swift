import SwiftUI

/// The level lessons are written for.
struct NewPathLevelPicker: View {
    @Bindable var model: NewPathModel

    var body: some View {
        CardSection(title: "Level", footer: "Lessons are written for this level.") {
            HStack(spacing: 10) {
                ForEach(LessonMode.allCases.filter(\.isLesson)) { mode in
                    PathLevelOption(mode: mode, isSelected: model.level == mode) {
                        withAnimation(.snappy) { model.level = mode }
                    }
                }
            }
        }
    }
}
