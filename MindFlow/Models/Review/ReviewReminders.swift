import Foundation
import Observation
import UserNotifications

/// Daily reminders when review cards are due: the setting, the permission,
/// and the pending notifications, kept in line with the cards so a reminder
/// never announces cards that were already reviewed.
@Observable
final class ReviewReminders: NSObject, UNUserNotificationCenterDelegate {
    private(set) var isEnabled: Bool
    /// Minutes after midnight, local time.
    private(set) var time: Int
    /// The notification permission was denied: reminders can't be shown.
    private(set) var isDenied = false
    /// Set when a reminder is tapped; whoever opens Review clears it.
    var openReviewRequested = false

    /// Offered once, after a quiz adds cards, while reminders are off.
    var shouldOffer: Bool { !isEnabled && !defaults.bool(forKey: Key.offered) }

    /// 7 PM: after work or school, before the evening is over.
    static let defaultTime = 19 * 60
    nonisolated private static let identifierPrefix = "review-reminder-"

    private let defaults: UserDefaults
    private let center: (any NotificationScheduling)?
    private var dueDates: [Date] = []

    private enum Key {
        static let enabled = "reminders.enabled"
        static let time = "reminders.time"
        static let offered = "reminders.offered"
    }

    /// `center` is `nil` in tests and previews.
    init(defaults: UserDefaults = .standard, center: (any NotificationScheduling)? = UNUserNotificationCenter.current()) {
        self.defaults = defaults
        self.center = center
        isEnabled = defaults.bool(forKey: Key.enabled)
        time = defaults.object(forKey: Key.time) as? Int ?? Self.defaultTime
        super.init()
        (center as? UNUserNotificationCenter)?.delegate = self
    }

    /// The time as a date today, for a time picker.
    var timeOfDay: Date {
        Calendar.current.date(bySettingHour: time / 60, minute: time % 60, second: 0, of: .now) ?? .now
    }

    func markOffered() {
        defaults.set(true, forKey: Key.offered)
    }

    /// Asks for permission the first time; stays off when it's denied.
    func setEnabled(_ enabled: Bool) async {
        markOffered()
        if enabled, let center {
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            isDenied = !granted
            guard granted else { return }
        }
        isEnabled = enabled
        defaults.set(enabled, forKey: Key.enabled)
        await reschedule()
    }

    func setTime(_ date: Date) async {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        time = (components.hour ?? 19) * 60 + (components.minute ?? 0)
        defaults.set(time, forKey: Key.time)
        await reschedule()
    }

    /// Re-reads the permission: it can be changed in the Settings app.
    func refreshPermission() async {
        guard let center else { return }
        isDenied = await center.authorizationStatus() == .denied
    }

    /// Plans the reminders again for these due dates.
    func update(dueDates: [Date]) async {
        self.dueDates = dueDates
        await reschedule()
    }

    private func reschedule() async {
        guard let center else { return }
        let pending = await center.pendingIdentifiers()
            .filter { $0.hasPrefix(Self.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard isEnabled else { return }

        let reminders = ReviewReminder.plan(dueDates: dueDates, now: .now, hour: time / 60, minute: time % 60)
        for (index, reminder) in reminders.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Time to review")
            content.body = String(AttributedString(localized: "^[\(reminder.dueCount) card](inflect: true) ready. A few minutes now helps it stick.").characters)
            content.sound = .default
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
            let request = UNNotificationRequest(
                identifier: Self.identifierPrefix + String(index),
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            )
            try? await center.add(request)
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.notification.request.identifier.hasPrefix(Self.identifierPrefix) else { return }
        await MainActor.run { openReviewRequested = true }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
