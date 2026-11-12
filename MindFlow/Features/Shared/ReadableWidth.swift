import SwiftUI

extension View {
    /// Keeps the scroll content below in a centered column at most `width`
    /// wide, so lines stay readable on iPad and in wide windows. No change
    /// on iPhone, where the screen is narrower than the column.
    func readableWidth(_ width: CGFloat = ReadableWidth.column) -> some View {
        modifier(ReadableWidth(maxWidth: width))
    }

    /// Centers a bar or button pinned under scroll content in the same
    /// column.
    func readableBar(_ width: CGFloat = ReadableWidth.column) -> some View {
        frame(maxWidth: width).frame(maxWidth: .infinity)
    }
}

struct ReadableWidth: ViewModifier {
    /// About 75 characters of body text.
    static let column: CGFloat = 720

    let maxWidth: CGFloat
    @State private var margin: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .contentMargins(.horizontal, margin, for: .scrollContent)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                margin = max(0, (width - maxWidth) / 2)
            }
    }
}
