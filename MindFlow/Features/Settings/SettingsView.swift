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
                    Text("Unlimited full lessons. Free: \(router.allowance.remaining) of \(CloudAllowance.monthlyLimit) cloud answers left this month.")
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
                    Label("Cloud AI", systemImage: "cloud")
                }
                .disabled(!router.isCloudAvailable)
            } footer: {
                if router.isCloudAvailable {
                    Text("When on, full lessons and anything this device can't handle go to Apple's Private Cloud Compute. Only the conversation you're in is sent, and answers show where they were written.")
                } else {
                    Text("Cloud AI needs Apple Intelligence on this device.")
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
        .onAppear { router.refreshStatus() }
        .task { await reminders.refreshPermission() }
        .sheet(isPresented: $showsPaywall) { PaywallView() }
        .manageSubscriptionsSheet(isPresented: $showsManageSubscription)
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
