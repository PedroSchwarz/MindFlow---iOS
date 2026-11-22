import Foundation

/// Where a tap on a widget opens the app. The widget extension builds the
/// same URLs in `MindFlowWidgets/SharedReviews.swift`.
enum WidgetLink: String {
    /// The Review tab.
    case review
    /// Home, ready to type a question.
    case ask

    static let scheme = "mindflow"

    init?(_ url: URL) {
        guard url.scheme == Self.scheme, let host = url.host() else { return nil }
        self.init(rawValue: host)
    }
}
