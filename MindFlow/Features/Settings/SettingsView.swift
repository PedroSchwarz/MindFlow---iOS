import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(AIRouter.self) private var router
    @Environment(ProfileStore.self) private var profile
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(ReviewReminders.self) private var reminders
    @Environment(\.dismiss) private var dismiss

    @State private var showsPaywall = false
    @State private var showsManageSubscription = false

    var body: some View {
        @Bindable var router = router
        NavigationStack {
            Form {
                Section("Profile") {
                    TextField("Name", text: Binding(
                        get: { profile.name },
                        set: { profile.update(name: $0) }
                    ))
                    .textContentType(.givenName)
                    NavigationLink {
                        InterestsEditor()
                    } label: {
                        LabeledContent("Interests") {
                            Text(profile.interests.map { String(localized: $0.name) }
                                .formatted(.list(type: .and, width: .short)))
                                .lineLimit(1)
                        }
                    }
                }

                Section {
                    if subscriptions.hasPremium {
                        Label("MindFlow Premium is active", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.tint)
                        Button("Manage Subscription") { showsManageSubscription = true }
                    } else {
                        Button {
                            showsPaywall = true
                        } label: {
                            Label("Get MindFlow Premium", systemImage: "sparkles")
                        }
                    }
                } header: {
                    Text("MindFlow Premium")
                } footer: {
                    if !subscriptions.hasPremium {
                        Text("Unlimited lessons by Gemini. Free: \(router.allowance.remaining) of \(CloudAllowance.monthlyLimit) cloud answers left this month.")
                    }
                }

                ReminderSection()

                Section {
                    LabeledContent {
                        Text(statusText)
                            .foregroundStyle(router.onDeviceStatus == .available ? .green : .secondary)
                    } label: {
                        Label("On-device AI", systemImage: "iphone")
                    }
                } footer: {
                    Text("Quizzes, explanations and quick answers are written on this device. Nothing leaves it.")
                }

                Section {
                    Toggle(isOn: $router.allowsCloud) {
                        Label("Cloud AI (Gemini)", systemImage: "cloud")
                    }
                    .disabled(!router.isCloudConfigured)
                } footer: {
                    if router.isCloudConfigured {
                        Text("When on, full lessons and anything this device can't handle go to Gemini. Only the conversation you're in is sent, and answers show where they were written.")
                    } else {
                        Text("Cloud AI isn't set up in this build.")
                    }
                }

                Section("About") {
                    Link(destination: AppLinks.support) {
                        Label("Help & Support", systemImage: "questionmark.circle")
                    }
                    Link(destination: AppLinks.privacy) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                    Link(destination: AppLinks.terms) {
                        Label("Terms of Use", systemImage: "doc.text")
                    }
                }

            #if DEBUG
                Section("Debug") {
                    Button("Restart onboarding", role: .destructive) {
                        dismiss()
                        UserDefaults.standard.removeObject(forKey: "premiumOffered")
                        profile.reset()
                    }
                }
            #endif
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { dismiss() }
                }
            }
            .onAppear { router.refreshStatus() }
            .task { await reminders.refreshPermission() }
            .sheet(isPresented: $showsPaywall) { PaywallView() }
            .manageSubscriptionsSheet(isPresented: $showsManageSubscription)
        }
        .presentationDetents([.medium, .large])
    }

    private var statusText: LocalizedStringKey {
        switch router.onDeviceStatus {
        case .available: "Available"
        case .deviceNotEligible: "Not supported on this device"
        case .appleIntelligenceOff: "Turn on Apple Intelligence"
        case .modelNotReady: "Downloading…"
        case .unsupportedLanguage: "Language not supported"
        case .unavailable: "Unavailable"
        }
    }
}

/// Turns review reminders on or off and sets their time.
private struct ReminderSection: View {
    @Environment(ReviewReminders.self) private var reminders
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            Toggle(isOn: Binding(
                get: { reminders.isEnabled },
                set: { enabled in Task { await reminders.setEnabled(enabled) } }
            )) {
                Label("Review reminders", systemImage: "bell.badge")
            }
            if reminders.isEnabled {
                DatePicker(
                    "Time",
                    selection: Binding(
                        get: { reminders.timeOfDay },
                        set: { date in Task { await reminders.setTime(date) } }
                    ),
                    displayedComponents: .hourAndMinute
                )
            }
            if reminders.isDenied {
                Button("Allow notifications in Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
            }
        } footer: {
            Text(reminders.isDenied
                 ? "Notifications are off for MindFlow."
                 : "A nudge on days when cards are due, and only then.")
        }
        .animation(.default, value: reminders.isEnabled)
    }
}

/// Picks which topics Home and lessons lean on; at least one stays picked.
private struct InterestsEditor: View {
    @Environment(ProfileStore.self) private var profile

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                InterestsGrid(selection: Binding(
                    get: { Set(profile.interestIDs) },
                    set: { profile.update(interestIDs: $0) }
                ))
                Text("Keep at least one. Starter questions on Home come from these.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Interests")
        .navigationBarTitleDisplayMode(.inline)
    }
}
