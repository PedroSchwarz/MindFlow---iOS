import SwiftUI

/// A small symbol tight against its text.
struct AnswerLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            configuration.icon.font(.caption2.weight(.bold))
            configuration.title.fixedSize(horizontal: false, vertical: true)
        }
    }
}
