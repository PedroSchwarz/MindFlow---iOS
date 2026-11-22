import Foundation

/// What the app shares with the widgets. Keep these in step with
/// `WidgetSync` and `WidgetLink` in the app.
enum SharedReviews {
    static let appGroup = "group.com.pedroschwarz.mindflow"
    static let dueDatesKey = "widget.reviewDueDates"
    static let reviewKind = "ReviewWidget"
    static let askKind = "AskWidget"

    static let reviewURL = URL(string: "mindflow://review")!
    static let askURL = URL(string: "mindflow://ask")!

    /// Every review card's due date, soonest first.
    static func dueDates() -> [Date] {
        (UserDefaults(suiteName: appGroup)?.array(forKey: dueDatesKey) as? [Date] ?? []).sorted()
    }
}
