import SwiftUI

extension Text {
    /// Text VoiceOver reads with the voice for `languageTag`, such as a
    /// German phrase in an English lesson. Looks the same as `Text(string)`.
    init(_ string: String, spokenIn languageTag: String) {
        var attributed = AttributedString(string)
        attributed.languageIdentifier = languageTag
        self.init(attributed)
    }
}

extension DynamicTypeSize {
    /// How much a fixed icon box grows to keep holding its symbol: not at
    /// all at the standard sizes, then in steps at the accessibility ones.
    var iconScale: CGFloat {
        switch self {
        case .accessibility1: 1.25
        case .accessibility2: 1.4
        case .accessibility3: 1.55
        case .accessibility4: 1.65
        case .accessibility5: 1.75
        default: 1
        }
    }
}

/// A row at the standard text sizes, and a column at the accessibility
/// ones, where its items no longer fit side by side.
struct AdaptiveStack<Content: View>: View {
    var spacing: CGFloat?
    var columnAlignment: HorizontalAlignment = .leading
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: columnAlignment, spacing: spacing))
            : AnyLayout(HStackLayout(spacing: spacing))
        layout { content }
    }
}
