import SwiftUI

/// Creates the path, showing progress while it's planned.
struct NewPathCreateButton: View {
    let model: NewPathModel
    let onCreate: () -> Void

    var body: some View {
        Button(action: onCreate) {
            HStack(spacing: 10) {
                if model.isPlanning {
                    ProgressView()
                        .tint(.white)
                    Text("Planning your path…")
                } else {
                    Image(systemName: "map")
                    Text("Create path")
                }
            }
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .controlSize(.large)
        .disabled(!model.canCreate)
        .frame(maxWidth: 480)
        .padding(.horizontal, Theme.Spacing.page)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .animation(Theme.Motion.quick, value: model.isPlanning)
    }
}
