import Foundation
import Observation

/// Gemini requests a free learner gets each calendar month, for when the
/// device can't answer on its own.
///
/// Counted on the device so the UI can show what's left; the proxy enforces
/// the real limit per App Attest key before release.
@Observable
final class CloudAllowance {
    static let monthlyLimit = 5

    private(set) var used: Int
    private var month: String

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar

    private enum Key {
        static let used = "cloudAllowance.used"
        static let month = "cloudAllowance.month"
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init, calendar: Calendar = .current) {
        self.defaults = defaults
        self.now = now
        self.calendar = calendar
        used = defaults.integer(forKey: Key.used)
        month = defaults.string(forKey: Key.month) ?? ""
    }

    var remaining: Int {
        month == currentMonth ? max(0, Self.monthlyLimit - used) : Self.monthlyLimit
    }

    /// Spends one request; starts over in a new month.
    func consume() {
        if month != currentMonth {
            month = currentMonth
            used = 0
        }
        used += 1
        defaults.set(used, forKey: Key.used)
        defaults.set(month, forKey: Key.month)
    }

    private var currentMonth: String {
        let parts = calendar.dateComponents([.year, .month], from: now())
        return "\(parts.year ?? 0)-\(parts.month ?? 0)"
    }
}
