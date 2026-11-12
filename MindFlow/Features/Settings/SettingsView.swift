import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(AIRouter.self) private var router
    @Environment(ProfileStore.self) private var profile
    @Environment(SubscriptionStore.self) private var subscriptions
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

                Section {
                    LabeledContent {
                        Text(statusText)
                            .foregroundStyle(router.onDeviceStatus == .available ? .green : .secondary)
                    } label: {
                        Label("On-device AI", systemImage: "iphone")
                    }
                } footer: {
                    Text("Quizzes, explanations and quick answers are written on this iPhone. Nothing leaves it.")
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
                        Text("Add a Gemini key in Config/Secrets.xcconfig to try cloud AI in development.")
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
