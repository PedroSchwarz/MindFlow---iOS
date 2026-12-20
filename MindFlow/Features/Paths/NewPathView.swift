import SwiftData
import SwiftUI

/// Asks for a goal, a level and optionally a topic, then has a model plan
/// the path. One scrolling page of cards, with the create button always in
/// reach at the bottom.
struct NewPathView: View {
    let onCreated: (LearningPath) -> Void

    @Environment(AIRouter.self) private var router
    @Environment(ProfileStore.self) private var profile
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model = NewPathModel()
    @State private var showsPaywall = false
    /// A language path a free learner tried to create, waiting on Premium.
    @State private var languageNeedingPremium: PracticeLanguage?
    @FocusState private var isGoalFocused: Bool

    private var topics: [Topic] {
        let interests = profile.interests
        return interests + (Topic.builtIns + profile.customTopics.map(\.topic)).filter { !interests.contains($0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    NewPathHeader()
                    NewPathGoalField(model: model, isFocused: $isGoalFocused, onSubmit: create)
                    NewPathLevelPicker(model: model)
                    NewPathTopicPicker(model: model, topics: topics)
                    NewPathSpeakingPicker(model: model)
                    if let error = model.error {
                        NewPathErrorCard(error: error, onGetPremium: showPaywall)
                            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, Theme.Spacing.page)
                .padding(.top, 4)
                .padding(.bottom, 24)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(.canvas)
            .disabled(model.isPlanning)
            .safeAreaBar(edge: .bottom) { NewPathCreateButton(model: model, onCreate: create) }
            .animation(Theme.Motion.standard, value: model.trimmedGoal.isEmpty)
            .animation(Theme.Motion.standard, value: model.error)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                        .disabled(model.isPlanning)
                }
            }
            .sheet(isPresented: $showsPaywall) { PaywallView() }
            .sheet(item: $languageNeedingPremium) { language in
                LanguagePremiumSheet(language: language, onUnlocked: create)
            }
            .onAppear {
                isGoalFocused = true
                #if DEBUG
                // Launch with `-ShowLanguagePremium YES` to see the sheet.
                if UserDefaults.standard.bool(forKey: "ShowLanguagePremium") {
                    isGoalFocused = false
                    languageNeedingPremium = .german
                }
                #endif
            }
            .interactiveDismissDisabled(model.isPlanning)
            .sensoryFeedback(.selection, trigger: model.level)
            .sensoryFeedback(.selection, trigger: model.topicID)
        }
    }

    private func showPaywall() {
        showsPaywall = true
    }

    private func create() {
        guard model.canCreate else { return }
        isGoalFocused = false
        // Lessons written on the device get languages wrong too often:
        // language paths are Premium, asked before anything is planned.
        if let language = model.languageToPractice, !subscriptions.hasPremium {
            languageNeedingPremium = language
            return
        }
        Task {
            if let path = await model.create(using: router, in: modelContext) {
                dismiss()
                onCreated(path)
            }
        }
    }
}
