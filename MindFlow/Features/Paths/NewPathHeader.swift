import SwiftUI

/// The sheet's title and what a path is.
struct NewPathHeader: View {

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("New path")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Text("Tell MindFlow what you want to learn. It plans a few steps, each a lesson and a quiz.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
