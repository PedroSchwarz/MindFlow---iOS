import SwiftUI

/// Turns review reminders on or off and sets their time. The controls
/// edit local copies; the store catches up asynchronously, since turning
/// reminders on first asks for permission and may be refused.
struct ReminderSection: View {
    @Environment(ReviewReminders.self) private var reminders
    @Environment(\.openURL) private var openURL
    @State private var isEnabled = false
    @State private var time = Date.now

    var body: some View {
        Section {
            Toggle(isOn: $isEnabled) {
                Label("Review reminders", systemImage: "bell.badge")
            }
            if reminders.isEnabled {
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
            }
            if reminders.isDenied {
                Button("Allow notifications in Settings", action: openNotificationSettings)
            }
        } footer: {
            Text(reminders.isDenied
                 ? "Notifications are off for MindFlow."
                 : "A nudge on days when cards are due, and only then.")
        }
        .animation(.default, value: reminders.isEnabled)
        .onChange(of: reminders.isEnabled, initial: true) { _, enabled in isEnabled = enabled }
        .onChange(of: reminders.time, initial: true) { time = reminders.timeOfDay }
        .onChange(of: isEnabled) { _, enabled in setEnabled(enabled) }
        .onChange(of: time) { _, date in setTime(date) }
    }

    private func setEnabled(_ enabled: Bool) {
        guard enabled != reminders.isEnabled else { return }
        Task {
            await reminders.setEnabled(enabled)
            // Back off when permission was refused.
            isEnabled = reminders.isEnabled
        }
    }

    private func setTime(_ date: Date) {
        guard date != reminders.timeOfDay else { return }
        Task { await reminders.setTime(date) }
    }

    private func openNotificationSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            openURL(url)
        }
    }
}
