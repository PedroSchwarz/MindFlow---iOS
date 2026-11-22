import Foundation
import WidgetKit

/// Shares the review cards' due dates with the widgets through the App
/// Group. The widget extension reads them in `MindFlowWidgets/SharedReviews.swift`.
enum WidgetSync {
    static let appGroup = "group.com.pedroschwarz.mindflow"
    static let dueDatesKey = "widget.reviewDueDates"
    static let reviewKind = "ReviewWidget"

    /// Saves the dates and asks the review widget to redraw, only when they
    /// changed: reloads count against the widget's daily budget.
    static func update(dueDates: [Date]) {
        guard let defaults = UserDefaults(suiteName: appGroup) else { return }
        let dates = dueDates.sorted()
        guard defaults.array(forKey: dueDatesKey) as? [Date] != dates else { return }
        defaults.set(dates, forKey: dueDatesKey)
        WidgetCenter.shared.reloadTimelines(ofKind: reviewKind)
    }
}
